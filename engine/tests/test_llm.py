from __future__ import annotations

from datetime import date, datetime

import numpy as np
import pytest

from shiftplanner.evaluate import evaluate
from shiftplanner.llm.agent import AgentReply, run_agent
from shiftplanner.llm.client import LLMClient, LLMError, cache_key
from shiftplanner.llm.dates import resolve_date
from shiftplanner.llm.explain import (
    explain_facts, template_explanation, validate_explanation,
)
from shiftplanner.llm.metrics import evaluate_parse, load_dataset
from shiftplanner.llm.mock import MockLLM
from shiftplanner.llm.parse import parse_message
from shiftplanner.llm.parse_baseline import parse_baseline
from shiftplanner.llm.tools import AgentContext, who_is_working, employee_hours
from shiftplanner.scenario import load_scenario
from shiftplanner.simulator import generate_week
from shiftplanner.solvers import greedy, llm_only

SENT = datetime(2026, 7, 15, 21, 30)  # Wednesday evening


# ------------------------------------------------------------------ dates
@pytest.mark.parametrize("expr,expected", [
    ("bugün", date(2026, 7, 15)),
    ("yarın", date(2026, 7, 16)),
    ("öbür gün", date(2026, 7, 17)),
    ("cumartesi", date(2026, 7, 18)),
    ("salı", date(2026, 7, 21)),        # next Tuesday (this week's is past)
    ("haftaya salı", date(2026, 7, 21)),
    ("haftaya cumartesi", date(2026, 7, 25)),
    ("ayın 18'i", date(2026, 7, 18)),
    ("ayın 2'si", date(2026, 8, 2)),    # past day rolls to next month
    ("yarın akşam", date(2026, 7, 16)),
])
def test_date_resolver(expr, expected):
    assert resolve_date(expr, SENT) == expected


@pytest.mark.parametrize("expr,expected", [
    ("CUMARTESİ", date(2026, 7, 18)),     # İ used to lower() to i + U+0307 -> Cuma
    ("Cumartesi akşamı", date(2026, 7, 18)),
    ("CUMA", date(2026, 7, 17)),
    ("SALI", date(2026, 7, 21)),          # I -> ı, not i
    ("PERŞEMBE", date(2026, 7, 16)),
    ("YARIN", date(2026, 7, 16)),
    ("cumartesı", date(2026, 7, 18)),     # chat typo must not fall back to Cuma
])
def test_date_resolver_turkish_case(expr, expected):
    assert resolve_date(expr, SENT) == expected


def test_date_resolver_none():
    assert resolve_date("ne zaman", SENT) is None


# ------------------------------------------------------------------ client
def test_client_replay_miss_raises(tmp_path):
    client = LLMClient(mode="replay", cache_dir=tmp_path)
    with pytest.raises(LLMError, match="replay cache miss"):
        client.chat([{"role": "user", "content": "hi"}], prompt_version="t")


def test_client_record_roundtrip(tmp_path, monkeypatch):
    class FakeAPI(LLMClient):
        def _call_api(self, messages, json_mode, params):
            return "cached-answer", {"prompt_tokens": 10, "completion_tokens": 5}

    c1 = FakeAPI(mode="record", cache_dir=tmp_path / "c")
    r = c1.chat([{"role": "user", "content": "hi"}], prompt_version="t")
    assert r.content == "cached-answer" and not r.cached
    files = list((tmp_path / "c").glob("*.json"))
    assert len(files) == 1
    c2 = LLMClient(mode="replay", cache_dir=tmp_path / "c")
    r2 = c2.chat([{"role": "user", "content": "hi"}], prompt_version="t")
    assert r2.content == "cached-answer" and r2.cached


def test_cache_key_depends_on_prompt_version():
    msgs = [{"role": "user", "content": "x"}]
    k1 = cache_key("m", "v1", msgs, {}, False)
    k2 = cache_key("m", "v2", msgs, {}, False)
    assert k1 != k2


def test_client_rejects_bad_mode():
    with pytest.raises(ValueError):
        LLMClient(mode="bogus")


# ------------------------------------------------------------------ parse
def test_parse_with_mock_llm(scenario):
    mock = MockLLM()
    pr = parse_message("abi yarın gelemiyorum annem hastanede",
                       "Ece", SENT, scenario, mock)
    assert pr.intent in ("absence", "leave_request")
    assert pr.employee == "Ece"
    assert pr.resolved_dates and pr.resolved_dates[0] == "2026-07-16"
    assert pr.reason == "family"


def test_parse_without_llm_uses_baseline(scenario):
    pr = parse_message("bugün biraz geç kalcam", "Kaan", SENT, scenario, None)
    assert pr.intent == "late"
    assert pr.parse_source == "baseline"


def test_parse_unknown_name_clarifies(scenario):
    class Scripted(MockLLM):
        def chat(self, messages, **kw):
            from shiftplanner.llm.client import LLMResponse
            return LLMResponse(
                '{"intent": "absence", "employee": "Serkan", "counterpart": null, '
                '"date_expressions": ["yarın"], "shift": null, "reason": "other", '
                '"urgency": "next_day", "confidence": 0.5, '
                '"needs_clarification": false, "clarification_question": null}',
                "mock", cached=True)

    pr = parse_message("Serkan abi yarın gelemiyor dedi", "Emre", SENT, scenario, Scripted())
    # name not in the employee list -> nulled + clarification question (plan §8.7)
    assert pr.employee is None
    assert pr.needs_clarification
    assert pr.clarification_question


def test_parse_swap_counterpart(scenario):
    pr = parse_message("cumartesi akşamını Ece'yle değişsek olur mu",
                       "Mert", SENT, scenario, MockLLM())
    assert pr.intent == "swap"
    assert pr.employee == "Mert"


def test_parse_about_another_person(scenario):
    pr = parse_message("ali yine gelmedi napıcaz", "Emre", SENT, scenario, MockLLM())
    assert pr.needs_clarification  # ambiguous report needs a manager question


def test_parsed_request_matches_ek_b_schema(scenario):
    pr = parse_message("yarın akşam ben kalabilirim ekstra", "Can", SENT, scenario, MockLLM())
    d = pr.to_dict()
    for key in ("intent", "employee", "counterpart", "date_expressions",
                "resolved_dates", "shift", "reason", "urgency", "confidence",
                "needs_clarification", "clarification_question"):
        assert key in d


# ------------------------------------------------------------------ explain
def test_validate_explanation_numbers(scenario):
    facts = {"n_changed": 2, "changes": [], "violations": []}
    assert validate_explanation("2 atama değişti.", facts, scenario)
    assert not validate_explanation("5 atama değişti.", facts, scenario)


def test_explain_template_fallback_on_bad_numbers(scenario):
    class BadLLM(MockLLM):
        def chat(self, messages, **kw):
            from shiftplanner.llm.client import LLMResponse
            return LLMResponse("99 saat fazla mesai doğdu, Ali ve Kerem çalışıyor.",
                               "mock", cached=True)

    res = explain_facts({"n_changed": 1, "changes": [], "violations": []},
                        scenario, BadLLM())
    assert res.used_template_fallback


def test_explain_with_mock(scenario):
    facts = {"changes": [{"employee": "Can", "day": 6, "from": "MORNING", "to": "OFF"}],
             "n_changed": 1, "violations": []}
    res = explain_facts(facts, scenario, MockLLM())
    assert res.text and not res.used_template_fallback


def test_template_explanation_content():
    facts = {"changes": [{"employee": "Can", "day": 6, "from": "MORNING", "to": "OFF"}],
             "n_changed": 1, "violations": []}
    text = template_explanation(facts)
    assert "Can" in text and "Yeni kural ihlali yok" in text


# ------------------------------------------------------------------ agent
def test_agent_end_to_end_with_mock(scenario):
    state = generate_week(scenario, seed=9)
    plan, _ = greedy.solve(state.ctx, scenario, seed=9)
    ac = AgentContext(scenario, state.ctx, plan)
    mock = MockLLM()
    scripted = {"[AGENT]": '{"thought": "x", "tool": "who_is_working", '
                            '"tool_args": {"date_expr": "cumartesi"}, '
                            '"final_answer": null, "proposed_action": null}'}
    mock.scripted = {}
    # route by question content: first call asks for the tool, second answers
    class AgentMock(MockLLM):
        def chat(self, messages, **kw):
            from shiftplanner.llm.client import LLMResponse
            if len(messages) == 2:  # first turn -> call a tool
                return LLMResponse(
                    '{"thought": "look", "tool": "employee_hours", '
                    '"tool_args": {"name": "Ali"}, "final_answer": null, '
                    '"proposed_action": null}', "mock", cached=True)
            return LLMResponse(
                '{"thought": "done", "tool": null, "final_answer": "Ali bu hafta 45 saatte.", '
                '"proposed_action": {"type": "none", "summary": "no action"}}',
                "mock", cached=True)

    reply = run_agent("Ali kaç saatte bu hafta?", ac, AgentMock())
    assert isinstance(reply, AgentReply)
    assert reply.answer
    assert reply.proposed_action["type"] == "none"
    assert reply.tool_trace and reply.tool_trace[0]["tool"] == "employee_hours"


def test_agent_tools_direct(scenario):
    state = generate_week(scenario, seed=9)
    plan, _ = greedy.solve(state.ctx, scenario, seed=9)
    ac = AgentContext(scenario, state.ctx, plan)
    w = who_is_working(ac, "cumartesi")
    assert "date" in w and isinstance(w["working"], list)
    h = employee_hours(ac, "Ali")
    assert h["employee"] == "Ali" and h["weekly_hours"] >= 0


# ------------------------------------------------------------------ llm_only
def test_llm_only_with_mock(scenario):
    state = generate_week(scenario, seed=3)
    mock = MockLLM()
    mock.bind_scenario(scenario)
    # the naive mock plan must parse and score (with violations - that's the point)
    plan, info = llm_only.solve(state.ctx, scenario, seed=3, llm=mock)
    assert info.status == "ok"
    ev = evaluate(plan, state.ctx, scenario, collect_violations=False)
    assert ev.metrics["n_hard_violations"] > 0  # naive plans break rules


def test_llm_only_without_llm(scenario):
    state = generate_week(scenario, seed=3)
    plan, info = llm_only.solve(state.ctx, scenario, seed=3, llm=None)
    assert info.status == "no_llm"
    assert (plan.shift == 0).all()  # empty plan = no plan produced


# ------------------------------------------------------------------ dataset
def test_dataset_shape():
    records = load_dataset()
    assert len(records) == 120
    assert sum(r["split"] == "dev" for r in records) == 60
    assert sum(r["split"] == "test" for r in records) == 60
    assert sum(r["kind"] == "natural" for r in records) == 80
    assert sum(r["kind"] == "hard" for r in records) == 40
    assert all("gold" in r and "message" in r and "sender" in r for r in records)


def test_baseline_is_a_real_floor():
    scenario = load_scenario()
    records = load_dataset()

    def fn(r):
        return parse_baseline(r["message"], r["sender"],
                              datetime.fromisoformat(r["sent_at"]), scenario)

    m = evaluate_parse(records, fn)
    assert 0.4 <= m["acc_intent"] <= 0.95   # meaningful but far from perfect
    assert m["acc_date"] > 0.5
    assert m["acc_exact_match"] < 0.8       # the LLM has room to add value
