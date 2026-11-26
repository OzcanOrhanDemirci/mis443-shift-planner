from __future__ import annotations

from datetime import date, datetime

import json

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
class _Obj:
    def __init__(self, **kw):
        self.__dict__.update(kw)


def fake_message(text="ok", stop_reason="end_turn", tokens=(10, 5), category=None):
    """A Messages API reply as the SDK returns it: a thinking block first
    (thinking is on by default), then the text."""
    content = [_Obj(type="thinking", thinking="", signature="sig")]
    if text is not None:
        content.append(_Obj(type="text", text=text))
    return _Obj(
        content=content, stop_reason=stop_reason, model="claude-haiku-5-5",
        usage=_Obj(input_tokens=tokens[0], output_tokens=tokens[1]),
        stop_details=_Obj(category=category) if stop_reason == "refusal" else None)


class FakeSDK:
    """Stands in for anthropic.Anthropic: no network, no key, no SDK."""

    def __init__(self, *replies):
        self.replies = list(replies)
        self.requests: list[dict] = []
        self.messages = self

    def stream(self, **request):
        self.requests.append(request)
        reply = self.replies.pop(0) if len(self.replies) > 1 else self.replies[0]
        return _FakeStream(reply)


class _FakeStream:
    def __init__(self, reply):
        self.reply = reply

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def get_final_message(self):
        return self.reply


HI = [{"role": "system", "content": "be brief"}, {"role": "user", "content": "hi"}]


def test_client_replay_miss_raises(tmp_path):
    client = LLMClient(mode="replay", cache_dir=tmp_path)
    with pytest.raises(LLMError, match="replay cache miss") as err:
        client.chat([{"role": "user", "content": "hi"}], prompt_version="t")
    assert err.value.reason == "cache_miss"


def test_client_sends_a_messages_api_request(tmp_path, monkeypatch):
    monkeypatch.delenv("LLM_MODEL", raising=False)
    sdk = FakeSDK(fake_message('{"a": 1}'))
    schema = {"type": "object", "properties": {"a": {"type": "integer"}},
              "required": ["a"], "additionalProperties": False}
    client = LLMClient(mode="live", cache_dir=tmp_path, sdk_client=sdk)
    r = client.chat(HI, prompt_version="t", schema=schema, effort="medium", max_tokens=900)
    assert r.content == '{"a": 1}' and not r.cached  # the text block, not the thinking block
    req = sdk.requests[0]
    assert req["model"] == "claude-haiku-5-5"
    assert req["system"] == "be brief"
    assert req["messages"] == [{"role": "user", "content": "hi"}]
    assert req["max_tokens"] == 900
    assert req["output_config"] == {
        "effort": "medium", "format": {"type": "json_schema", "schema": schema}}
    # not accepted by this model: sampling parameters, a thinking budget, a prefill
    assert not {"temperature", "top_p", "top_k", "thinking"} & set(req)
    assert req["messages"][-1]["role"] == "user"
    assert list(tmp_path.glob("*.json")) == []  # live mode records nothing


def test_client_model_from_env_and_plain_text(tmp_path, monkeypatch):
    monkeypatch.setenv("LLM_MODEL", "claude-sonnet-5-5")
    sdk = FakeSDK(fake_message("merhaba"))
    client = LLMClient(mode="live", cache_dir=tmp_path, sdk_client=sdk)
    client.chat([{"role": "user", "content": "hi"}])
    req = sdk.requests[0]
    assert req["model"] == "claude-sonnet-5-5"
    assert req["output_config"] == {"effort": "low"}  # no schema: no format
    assert "system" not in req


def test_client_record_roundtrip(tmp_path):
    sdk = FakeSDK(fake_message("cached-answer", tokens=(10, 5)))
    c1 = LLMClient(mode="record", cache_dir=tmp_path / "c", sdk_client=sdk)
    r = c1.chat(HI, prompt_version="t")
    assert r.content == "cached-answer" and not r.cached
    assert (r.input_tokens, r.output_tokens) == (10, 5)
    files = list((tmp_path / "c").glob("*.json"))
    assert len(files) == 1
    import json
    rec = json.loads(files[0].read_text(encoding="utf-8"))
    assert rec["input_tokens"] == 10 and rec["output_tokens"] == 5
    assert rec["model"] == "claude-haiku-5-5" and rec["effort"] == "low"
    assert rec["system"] == "be brief" and rec["content"] == "cached-answer"

    # replay needs neither a key nor the SDK
    c2 = LLMClient(mode="replay", cache_dir=tmp_path / "c")
    r2 = c2.chat(HI, prompt_version="t")
    assert r2.content == "cached-answer" and r2.cached
    assert (r2.input_tokens, r2.output_tokens) == (10, 5)

    # recording again skips what is already there
    again = c1.chat(HI, prompt_version="t")
    assert again.cached and len(sdk.requests) == 1
    assert c1.n_calls == 1 and (c1.input_tokens, c1.output_tokens) == (10, 5)
    assert c1.cost_usd == pytest.approx((10 * 0.10 + 5 * 0.50) / 1e6)


def test_client_refusal_is_an_error_and_is_not_recorded(tmp_path):
    sdk = FakeSDK(fake_message(None, stop_reason="refusal", tokens=(12, 0),
                               category="general_harms"))
    client = LLMClient(mode="record", cache_dir=tmp_path, sdk_client=sdk)
    with pytest.raises(LLMError, match="declined") as err:
        client.chat(HI, prompt_version="t")
    assert err.value.reason == "refusal" and "general_harms" in str(err.value)
    assert client.last_error is err.value
    assert list(tmp_path.glob("*.json")) == []
    assert client.n_calls == 1 and client.input_tokens == 12  # billed all the same


def test_client_cut_off_reply_is_an_error(tmp_path):
    # thinking can use the whole budget: the reply then has no text at all
    for text in (None, '{"assignments": [{"employee_id": "e0'):
        sdk = FakeSDK(fake_message(text, stop_reason="max_tokens"))
        client = LLMClient(mode="record", cache_dir=tmp_path, sdk_client=sdk)
        with pytest.raises(LLMError, match="max_tokens") as err:
            client.chat(HI, prompt_version="t", max_tokens=64)
        assert err.value.reason == "max_tokens"
    assert list(tmp_path.glob("*.json")) == []


def test_client_reply_without_text_is_an_error(tmp_path):
    client = LLMClient(mode="live", cache_dir=tmp_path, sdk_client=FakeSDK(fake_message(None)))
    with pytest.raises(LLMError) as err:
        client.chat(HI)
    assert err.value.reason == "empty"


def test_client_without_key_or_sdk_raises_llm_error(tmp_path, monkeypatch):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    client = LLMClient(mode="live", cache_dir=tmp_path)
    with pytest.raises(LLMError) as err:
        client.chat(HI)
    # "config" when the optional anthropic package is not installed
    assert err.value.reason in ("auth", "config")


def test_cache_key_covers_everything_that_changes_the_reply():
    msgs = [{"role": "user", "content": "x"}]
    schema = {"type": "object"}
    base = dict(model="m", prompt_version="v1", system="s", messages=msgs,
                schema=schema, effort="low")
    changed = dict(
        model="m2", prompt_version="v2", system="s2",
        messages=[{"role": "user", "content": "y"}],
        schema={"type": "array"}, effort="high")
    keys = {cache_key(**base)}
    for field, value in changed.items():
        keys.add(cache_key(**{**base, field: value}))
    assert len(keys) == 1 + len(changed)
    assert cache_key(**base) != cache_key(**{**base, "schema": None})
    assert cache_key(**base) == cache_key(**dict(base))  # stable


def test_cache_key_is_the_recorded_file_name(tmp_path):
    client = LLMClient(mode="record", cache_dir=tmp_path, model="m",
                       sdk_client=FakeSDK(fake_message("x")))
    client.chat(HI, prompt_version="t", schema={"type": "object"}, effort="high")
    key = cache_key("m", "t", "be brief", [{"role": "user", "content": "hi"}],
                    {"type": "object"}, "high")
    assert (tmp_path / f"{key}.json").exists()


def test_default_cache_dir_is_the_repository_data_folder():
    from shiftplanner.llm.client import DEFAULT_CACHE_DIR
    from shiftplanner.llm.metrics import DEFAULT_PATH
    assert DEFAULT_CACHE_DIR == DEFAULT_PATH.parent / "llm_cache"


def test_client_rejects_bad_mode_and_effort(tmp_path):
    with pytest.raises(ValueError):
        LLMClient(mode="bogus")
    with pytest.raises(ValueError):
        LLMClient(mode="replay", cache_dir=tmp_path).chat(HI, effort="extreme")


def test_real_sdk_request_and_reply(tmp_path):
    """The real anthropic SDK against a canned HTTP reply: checks that the
    installed SDK accepts the request and that its reply is read correctly."""
    anthropic = pytest.importorskip("anthropic")
    httpx2 = pytest.importorskip("httpx2")
    import json

    def event(name, data):
        return f"event: {name}\ndata: {json.dumps({'type': name, **data})}\n\n"

    sse = "".join([
        event("message_start", {"message": {
            "id": "msg_1", "type": "message", "role": "assistant", "content": [],
            "model": "claude-haiku-5-5", "stop_reason": None, "stop_sequence": None,
            "usage": {"input_tokens": 321, "output_tokens": 1}}}),
        event("content_block_start", {"index": 0, "content_block": {
            "type": "thinking", "thinking": "", "signature": ""}}),
        event("content_block_delta", {"index": 0, "delta": {
            "type": "signature_delta", "signature": "abc"}}),
        event("content_block_stop", {"index": 0}),
        event("content_block_start", {"index": 1, "content_block": {
            "type": "text", "text": ""}}),
        event("content_block_delta", {"index": 1, "delta": {
            "type": "text_delta", "text": '{"intent": '}}),
        event("content_block_delta", {"index": 1, "delta": {
            "type": "text_delta", "text": '"late"}'}}),
        event("content_block_stop", {"index": 1}),
        event("message_delta", {"delta": {"stop_reason": "end_turn", "stop_sequence": None},
                                "usage": {"output_tokens": 45}}),
        event("message_stop", {}),
    ])
    seen: list[dict] = []

    def handler(request):
        seen.append({"url": str(request.url), "body": json.loads(request.content),
                     "key": request.headers.get("x-api-key")})
        return httpx2.Response(200, headers={"content-type": "text/event-stream"},
                               content=sse.encode("utf-8"))

    sdk = anthropic.Anthropic(
        api_key="test-key", max_retries=0,
        http_client=anthropic.DefaultHttpxClient(transport=httpx2.MockTransport(handler)))
    schema = {"type": "object", "properties": {"intent": {"type": "string"}},
              "required": ["intent"], "additionalProperties": False}
    client = LLMClient(mode="record", cache_dir=tmp_path, sdk_client=sdk)
    r = client.chat(HI, prompt_version="t", schema=schema)
    assert r.content == '{"intent": "late"}'
    assert (r.input_tokens, r.output_tokens) == (321, 45)
    body = seen[0]["body"]
    assert seen[0]["url"].endswith("/v1/messages") and body["stream"] is True
    assert body["model"] == "claude-haiku-5-5" and body["system"] == "be brief"
    assert body["output_config"] == {
        "effort": "low", "format": {"type": "json_schema", "schema": schema}}
    # the key travels in a header and never reaches the recording
    assert "test-key" not in next(tmp_path.glob("*.json")).read_text(encoding="utf-8")


def test_real_sdk_auth_error_becomes_llm_error(tmp_path):
    anthropic = pytest.importorskip("anthropic")
    httpx2 = pytest.importorskip("httpx2")

    def handler(request):
        return httpx2.Response(401, json={"type": "error", "error": {
            "type": "authentication_error", "message": "invalid x-api-key"}})

    sdk = anthropic.Anthropic(
        api_key="wrong", max_retries=0,
        http_client=anthropic.DefaultHttpxClient(transport=httpx2.MockTransport(handler)))
    client = LLMClient(mode="live", cache_dir=tmp_path, sdk_client=sdk)
    with pytest.raises(LLMError) as err:
        client.chat(HI)
    assert err.value.reason == "auth" and "wrong" not in str(err.value)


# ------------------------------------------- refusal / cut-off at call sites
def _failing(tmp_path, stop_reason):
    sdk = FakeSDK(fake_message(None, stop_reason=stop_reason))
    return LLMClient(mode="live", cache_dir=tmp_path, sdk_client=sdk), sdk


@pytest.mark.parametrize("stop_reason", ["refusal", "max_tokens"])
def test_parse_falls_back_to_baseline(scenario, tmp_path, stop_reason):
    client, sdk = _failing(tmp_path, stop_reason)
    pr = parse_message("bugün biraz geç kalcam", "Kaan", SENT, scenario, client)
    assert pr.parse_source == "baseline_fallback" and pr.intent == "late"
    assert client.last_error.reason == stop_reason
    assert sdk.requests[0]["output_config"]["format"]["type"] == "json_schema"


@pytest.mark.parametrize("stop_reason", ["refusal", "max_tokens"])
def test_explain_falls_back_to_template(scenario, tmp_path, stop_reason):
    client, _ = _failing(tmp_path, stop_reason)
    facts = {"changes": [{"employee": "Can", "day": 6, "from": "MORNING", "to": "OFF"}],
             "n_changed": 1, "violations": []}
    res = explain_facts(facts, scenario, client)
    assert res.source == "template" and "Can" in res.text


@pytest.mark.parametrize("stop_reason", ["refusal", "max_tokens"])
def test_llm_only_reports_no_plan(scenario, tmp_path, stop_reason):
    client, sdk = _failing(tmp_path, stop_reason)
    state = generate_week(scenario, seed=3)
    plan, info = llm_only.solve(state.ctx, scenario, seed=3, llm=client)
    assert info.status == "llm_error" and info.extra["reason"] == stop_reason
    assert (plan.shift == 0).all()
    assert len(sdk.requests) == 1  # the same request again would not help


@pytest.mark.parametrize("stop_reason", ["refusal", "max_tokens"])
def test_agent_says_it_is_unavailable(scenario, tmp_path, stop_reason):
    client, _ = _failing(tmp_path, stop_reason)
    state = generate_week(scenario, seed=9)
    plan, _info = greedy.solve(state.ctx, scenario, seed=9)
    reply = run_agent("Ali kaç saatte?", AgentContext(scenario, state.ctx, plan), client)
    assert "kullanılamıyor" in reply.answer and reply.proposed_action is None


def test_parse_reads_a_schema_reply(scenario, tmp_path):
    sdk = FakeSDK(fake_message(
        '{"intent": "absence", "employee": "Ece", "counterpart": null, '
        '"date_expressions": ["yarın"], "shift": null, "reason": "family", '
        '"urgency": "next_day", "confidence": 0.9, '
        '"needs_clarification": false, "clarification_question": null}'))
    client = LLMClient(mode="live", cache_dir=tmp_path, sdk_client=sdk)
    pr = parse_message("abi yarın gelemiyorum annem hastanede", "Ece", SENT, scenario, client)
    assert pr.parse_source == "llm" and pr.intent == "absence"
    assert pr.resolved_dates == ["2026-07-16"] and pr.reason == "family"
    req = sdk.requests[0]
    assert req["output_config"]["effort"] == "low"
    assert "Ece" in req["system"] and req["messages"][0]["role"] == "user"


def test_reply_schemas_fit_structured_outputs():
    """Every object closes with additionalProperties false and requires all
    its properties; none of the unsupported keywords appear."""
    from shiftplanner.llm.prompts import AGENT_SCHEMA, PARSE_SCHEMA, PLAN_SCHEMA
    from shiftplanner.llm.tools import TOOLS

    def walk(node):
        if isinstance(node, dict):
            assert not {"minimum", "maximum", "minLength", "maxLength",
                        "multipleOf", "pattern"} & set(node)
            if node.get("type") == "object":
                assert node["additionalProperties"] is False
                assert set(node["required"]) == set(node["properties"])
            for v in node.values():
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)

    for schema in (PARSE_SCHEMA, AGENT_SCHEMA, PLAN_SCHEMA):
        walk(schema)
    assert set(AGENT_SCHEMA["properties"]["tool"]["anyOf"][0]["enum"]) == set(TOOLS)
    import inspect
    arg_names = set(AGENT_SCHEMA["properties"]["tool_args"]["properties"])
    for fn in TOOLS.values():
        assert set(inspect.signature(fn).parameters) - {"ac"} <= arg_names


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


def test_validate_explanation_accepts_numbers_written_inside_a_fact(scenario):
    # the 3 of "+3h" is a fact too: a text that quotes the overtime of a
    # change was rejected and replaced by the template
    facts = {"n_changed": 1, "violations": [], "changes": [
        {"employee": "Mehmet", "day": 4, "from": "MORNING/KITCHEN", "to": "MORNING/KITCHEN+3h"}]}
    assert validate_explanation(
        "Mehmet'in 4. gün vardiyası 3 saat uzatıldı; 1 değişiklik.", facts, scenario)
    assert not validate_explanation("Mehmet 2 saat fazla çalışacak.", facts, scenario)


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
    assert text.startswith("Can, 6. gün: MORNING → OFF.")


@pytest.mark.parametrize(("lang", "n", "suffix"), [
    ("en", 4, "And 1 more change."),
    ("en", 5, "And 2 more changes."),
    ("tr", 5, "Ve 2 değişiklik daha."),
])
def test_template_explanations_count_unlisted_changes(scenario, lang, n, suffix):
    names = ["Can", "Merve", "Ece", "Ali", "Tolga"]
    facts = {"changes": [{"employee": name, "weekday": "Friday", "from": "OFF", "to": "MORNING"}
                         for name in names[:n]]}
    mock = explain_facts(facts, scenario, MockLLM(), lang)
    assert not mock.used_template_fallback
    for text in (template_explanation(facts, lang), mock.text):
        assert suffix in text
        assert all(f"{name}, Friday:" in text for name in names[:3])
        assert all(name not in text for name in names[3:])


def test_template_explanation_names_the_day_the_app_sends():
    # the app sends the day's name and the cells in the words of its screen
    facts = {"changes": [{"employee": "Merve", "weekday": "Cumartesi",
                          "from": "Sabah · Karşılama", "to": "Rapor"}]}
    assert template_explanation(facts) == (
        "Merve, Cumartesi: Sabah · Karşılama → Rapor. Yeni kural ihlali yok.")
    mock = MockLLM()
    reply = mock.chat([{"role": "system", "content": "explanation"},
                       {"role": "user", "content": "Facts (JSON): " + json.dumps(facts)}])
    assert reply.content.startswith("Merve, Cumartesi: Sabah · Karşılama → Rapor.")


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
                # the reply schema carries every argument; unused ones are null
                return LLMResponse(
                    '{"tool": "employee_hours", '
                    '"tool_args": {"date_expr": null, "shift": null, "name": "Ali", '
                    '"employee": null, "position": null, "reason": null, "rule": null}, '
                    '"final_answer": null, "proposed_action": null}', "mock", cached=True)
            # the model's own turn and the tool result came back, in that order
            assert [m["role"] for m in messages] == ["system", "user", "assistant", "user"]
            return LLMResponse(
                '{"tool": null, "tool_args": {}, "final_answer": "Ali bu hafta 45 saatte.", '
                '"proposed_action": {"type": "repair", "summary": "Ali için onarım"}}',
                "mock", cached=True)

    reply = run_agent("Ali kaç saatte bu hafta?", ac, AgentMock())
    assert isinstance(reply, AgentReply)
    assert reply.answer
    assert reply.proposed_action["type"] == "repair"
    assert reply.tool_trace and reply.tool_trace[0]["tool"] == "employee_hours"
    assert reply.tool_trace[0]["args"] == {"name": "Ali"}
    assert reply.tool_trace[0]["result"]["employee"] == "Ali"


def test_agent_tools_direct(scenario):
    from shiftplanner.llm.tools import check_change, explain_violation, what_if
    state = generate_week(scenario, seed=9)
    plan, _ = greedy.solve(state.ctx, scenario, seed=9)
    ac = AgentContext(scenario, state.ctx, plan)
    w = who_is_working(ac, "cumartesi")
    assert "date" in w and isinstance(w["working"], list)
    h = employee_hours(ac, "Ali")
    assert h["employee"] == "Ali" and h["weekly_hours"] >= 0
    # no rule named: every rule at once
    all_rules = explain_violation(ac)
    assert all_rules["rule"] == "ALL" and all_rules["count"] == sum(all_rules["by_rule"].values())
    # money and broken rules are reported apart, not as one penalised objective
    day = state.ctx.week_start.isoformat()
    wi = what_if(ac, "Ali", day)
    assert {"cost_delta_try", "new_hard_violations", "currently_assigned"} <= set(wi)
    assert abs(wi["cost_delta_try"]) < 100_000
    # a word instead of a code is an error the model can read, not a crash
    assert "error" in check_change(ac, "Ali", day, "EVENING", "kasa")
    assert "error" in check_change(ac, "Ali", day, "AFTERNOON")


def test_agent_first_message_carries_week_today_and_positions(scenario):
    from datetime import date as _date
    state = generate_week(scenario, seed=9)
    plan, _ = greedy.solve(state.ctx, scenario, seed=9)
    mock = MockLLM()
    run_agent("Yarın kim var?", AgentContext(scenario, state.ctx, plan), mock,
              today=_date(2026, 7, 8))
    first = mock.calls[0][1]["content"]
    assert state.ctx.week_start.isoformat() in first and "Today is 2026-07-08" in first
    assert all(p in first for p in scenario.positions)


def test_parse_asks_when_no_day_can_be_resolved(scenario):
    class Scripted(MockLLM):
        def chat(self, messages, **kw):
            from shiftplanner.llm.client import LLMResponse
            return LLMResponse(
                '{"intent": "absence", "employee": "Ece", "counterpart": null, '
                '"date_expressions": ["o gün"], "shift": null, "reason": null, '
                '"urgency": "future", "confidence": 0.6, '
                '"needs_clarification": false, "clarification_question": null}',
                "mock", cached=True)

    pr = parse_message("yokum ben o gün", "Ece", SENT, scenario, Scripted())
    assert pr.resolved_dates == [None]
    assert pr.needs_clarification and pr.clarification_question == "Hangi gün için?"


def test_date_metric_treats_unresolved_as_no_date():
    from shiftplanner.llm.metrics import _dates_match
    assert _dates_match([None], []) and _dates_match([], [None]) and _dates_match([], [])
    assert _dates_match(["2026-07-16", None], ["2026-07-16"])
    assert not _dates_match(["2026-07-16"], []) and not _dates_match([], ["2026-07-16"])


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
