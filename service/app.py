"""Stateless FastAPI wrapper around the shiftplanner engine.

Auth: every call except /health carries `Authorization: Bearer <PocketBase
token>`; the token is verified against PocketBase's auth-refresh endpoint and
cached for 60 s. PB_URL comes from env. No tokens or message texts are ever
logged. Rate limits: 60 solves/user/hour, 50 LLM calls/user/day, 300 global
LLM calls/day -> HTTP 429 with a readable message.

Data: the app sends its business's own staff and settings with each call
(`business`, `employees`, `settings`); the service builds the scenario from
them and never stores anything. Without them the bundled sample beach club is
used. A request may only carry the caller's own business.
"""
from __future__ import annotations

import os
import time
from collections import defaultdict
from dataclasses import asdict
from datetime import date, datetime
from functools import lru_cache
from typing import Any

import httpx
from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from shiftplanner.business import sample_data, scenario_from_data
from shiftplanner.evaluate import evaluate
from shiftplanner.fatigue import score_plan
from shiftplanner.llm.agent import run_agent
from shiftplanner.llm.client import LLMClient, LLMError
from shiftplanner.llm.explain import explain_facts
from shiftplanner.llm.mock import MockLLM
from shiftplanner.llm.parse import parse_message
from shiftplanner.llm.tools import AgentContext
from shiftplanner.plan import Plan, WeekContext, make_context
from shiftplanner.repair import repair_for_event
from shiftplanner.rules import validate
from shiftplanner.scenario import Scenario, load_scenario
from shiftplanner.simulator import Disruption

app = FastAPI(title="shiftplanner-engine", version="0.2.0")

# The one solver the product offers: the memetic GA (the GA with local search
# on its best plans). The comparison methods (greedy, hill climbing,
# annealing, the plain GA, CP-SAT) run only in the notebook and experiments.
PRODUCT_SOLVER = "memetic_ga"
# Solver params a caller may tune, with upper bounds that keep a solve short.
PARAM_CAPS = {"population": 200, "max_generations": 1000, "patience": 200,
              "ls_every": 100, "ls_count": 10, "ls_budget": 200,
              "ls_final_budget": 1000}
MAX_EMPLOYEES = 200

PB_URL = os.environ.get("PB_URL", "http://127.0.0.1:8090")
AUTH_CACHE_S = 60
MAX_BODY_BYTES = 1_000_000
SOLVE_PER_USER_HOUR = int(os.environ.get("SOLVE_PER_USER_HOUR", 60))
LLM_PER_USER_DAY = int(os.environ.get("LLM_PER_USER_DAY", 50))
LLM_GLOBAL_DAY = int(os.environ.get("LLM_GLOBAL_DAY", 300))

_auth_cache: dict[str, tuple[float, dict]] = {}
_solve_counts: dict[str, list[float]] = defaultdict(list)
_llm_user_counts: dict[str, int] = defaultdict(int)
_llm_global_count = 0
_llm_day = date.today()


class PBUser(BaseModel):
    id: str
    role: str
    business: str | None = None


class AuthError(HTTPException):
    def __init__(self, detail: str):
        super().__init__(status_code=401, detail=detail)


async def pb_verify(token: str) -> PBUser:
    """Verify a PocketBase token via auth-refresh; cache for 60 s."""
    now = time.time()
    hit = _auth_cache.get(token)
    if hit and now - hit[0] < AUTH_CACHE_S:
        return PBUser(**hit[1])
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.post(
                f"{PB_URL}/api/collections/users/auth-refresh",
                headers={"Authorization": token},
            )
    except httpx.HTTPError as exc:
        raise AuthError(f"PocketBase unreachable: {exc.__class__.__name__}") from exc
    if resp.status_code != 200:
        raise AuthError("invalid or expired token")
    record = resp.json().get("record", {})
    data = {
        "id": record.get("id", ""),
        "role": record.get("role") or "employee",
        "business": record.get("business") or None,
    }
    _auth_cache[token] = (now, data)
    return PBUser(**data)


async def require_user(authorization: str = Header(default="")) -> PBUser:
    if not authorization.startswith("Bearer "):
        raise AuthError("missing bearer token")
    return await pb_verify(authorization[len("Bearer "):])


async def require_manager(user: PBUser = Depends(require_user)) -> PBUser:
    if user.role != "manager":
        raise HTTPException(status_code=403, detail="manager role required")
    return user


def _check_solve_limit(user: PBUser) -> None:
    now = time.time()
    bucket = _solve_counts[user.id]
    _solve_counts[user.id] = [t for t in bucket if now - t < 3600]
    if len(_solve_counts[user.id]) >= SOLVE_PER_USER_HOUR:
        raise HTTPException(status_code=429,
                            detail=f"solve limit reached ({SOLVE_PER_USER_HOUR}/hour)")
    _solve_counts[user.id].append(now)


def _check_llm_budget(user: PBUser) -> None:
    global _llm_day, _llm_global_count
    today = date.today()
    if _llm_day != today:
        _llm_day = today
        _llm_global_count = 0
        _llm_user_counts.clear()
    if _llm_user_counts[user.id] >= LLM_PER_USER_DAY or _llm_global_count >= LLM_GLOBAL_DAY:
        raise HTTPException(status_code=429, detail="LLM daily budget exhausted")
    _llm_user_counts[user.id] += 1
    _llm_global_count += 1


def get_llm(user: PBUser, scenario: Scenario) -> LLMClient:
    """Claude when a key is configured, MockLLM otherwise; budget-gated."""
    _check_llm_budget(user)
    if os.environ.get("ANTHROPIC_API_KEY"):
        return LLMClient(mode=os.environ.get("LLM_MODE") or "live")
    mock = MockLLM()
    mock.bind_scenario(scenario)
    return mock


@app.middleware("http")
async def body_limit(request: Request, call_next):
    if request.method == "POST":
        cl = int(request.headers.get("content-length", 0))
        if cl > MAX_BODY_BYTES:
            return JSONResponse(status_code=413, content={"detail": "body too large"})
    return await call_next(request)


# ------------------------------------------------------------------- schemas
class EmployeeIn(BaseModel):
    """A staff record as stored in PocketBase (extra record fields ignored)."""

    id: str = Field(min_length=1, max_length=40)
    display_name: str = Field(min_length=1, max_length=80)
    role: str = Field(default="", max_length=40)
    positions: list[str] = Field(default_factory=list, max_length=30)
    primary: str | None = None
    experience: int = Field(default=1, ge=1, le=3)
    is_key: bool = False
    planned: bool = True
    tags: list[str] = Field(default_factory=list, max_length=30)
    active: bool = True


class BusinessData(BaseModel):
    """The caller's business data; all absent -> the bundled sample."""

    business: str | None = None
    employees: list[EmployeeIn] | None = Field(default=None, max_length=MAX_EMPLOYEES)
    settings: dict[str, Any] | None = None


class WeekContextIn(BaseModel):
    week_start: date
    event_nights: dict[int, int] = Field(default_factory=dict)
    approved_leaves: dict[str, list[int]] = Field(default_factory=dict)
    season_ot_so_far: dict[str, float] = Field(default_factory=dict)
    prev_tail: dict[str, list[int]] | None = None


class SolveRequest(BusinessData):
    week: WeekContextIn
    method: str = PRODUCT_SOLVER
    seed: int = 0
    params: dict[str, float] = Field(default_factory=dict)


class PlanIn(BaseModel):
    week_start: date
    assignments: list[dict]


class ValidateRequest(PlanIn, BusinessData):
    """A plan document, optionally with its week context and business data."""

    week: WeekContextIn | None = None


class RepairRequest(BusinessData):
    week: WeekContextIn
    plan: PlanIn
    event: dict  # kind, day, arrive_day, arrive_hour, employee, counterpart, other_day, message


class ParseRequest(BusinessData):
    message: str = Field(max_length=1000)
    sender: str = Field(max_length=80)
    sent_at: datetime
    lang: str = Field(default="tr", max_length=5)  # "en": the question in English


class ExplainRequest(BusinessData):
    facts: dict
    lang: str = Field(default="tr", max_length=5)  # "en": the text in English


class AgentRequest(BusinessData):
    question: str = Field(max_length=1000)
    plan: PlanIn
    week: WeekContextIn


# ------------------------------------------------------------------ helpers
@lru_cache(maxsize=1)
def _sample_scenario() -> Scenario:
    return load_scenario()


def scenario_for(req: BusinessData, user: PBUser) -> Scenario:
    """The scenario of the caller's business, or the sample when none is sent."""
    has_data = req.employees is not None or req.settings is not None
    if req.business is not None or has_data:
        if not user.business or req.business != user.business:
            raise HTTPException(status_code=403,
                                detail="business does not match the signed-in user")
    if not has_data:
        return _sample_scenario()
    employees = None
    if req.employees is not None:
        employees = [e.model_dump() for e in req.employees]
    try:
        return scenario_from_data(req.settings, employees)
    except (ValueError, KeyError, TypeError) as exc:
        raise HTTPException(status_code=422, detail=f"invalid business data: {exc}") from exc


def _build_ctx(w: WeekContextIn, scenario: Scenario) -> WeekContext:
    import numpy as np

    rng = np.random.default_rng(0)
    try:
        ctx = make_context(scenario, w.week_start, rng,
                           event_nights={int(k): v for k, v in w.event_nights.items()})
    except (ValueError, KeyError) as exc:
        raise HTTPException(status_code=422, detail=f"invalid week: {exc}") from exc
    ctx.approved_leaves = {k: set(v) for k, v in w.approved_leaves.items()}
    n = scenario.n_employees
    ctx.season_ot_so_far = np.zeros(n)
    for eid, val in w.season_ot_so_far.items():
        if eid in scenario.emp_index:
            ctx.season_ot_so_far[scenario.emp_index[eid]] = val
    if w.prev_tail:
        tail = np.full((n, 6), 0, dtype=np.int8)
        for eid, codes in w.prev_tail.items():
            if eid in scenario.emp_index and len(codes) == 6:
                tail[scenario.emp_index[eid]] = codes
        ctx.prev_tail = tail
    return ctx


def _parse_plan(plan_in: PlanIn, scenario: Scenario) -> Plan:
    try:
        return Plan.from_dict(plan_in.model_dump(), scenario)
    except (ValueError, KeyError, IndexError) as exc:
        raise HTTPException(status_code=422, detail=f"unparseable plan: {exc}") from exc


def _solver_params(solver, params: dict[str, float]) -> dict[str, Any]:
    known = getattr(solver, "DEFAULTS", {})
    out: dict[str, Any] = {}
    for key, value in params.items():
        if key not in known:
            raise HTTPException(status_code=400, detail=f"unknown solver param {key!r}")
        if key in PARAM_CAPS and not 1 <= value <= PARAM_CAPS[key]:
            raise HTTPException(status_code=400,
                                detail=f"{key} must be between 1 and {PARAM_CAPS[key]}")
        out[key] = type(known[key])(value)
    return out


def _evaluation(plan: Plan, ctx: WeekContext, scenario: Scenario) -> dict:
    """The week's figures of a plan, in the one shape every endpoint returns.

    /solve, /validate and /repair all answer with it, so a caller that stores
    it with each plan version shows one set of numbers for that version.
    """
    ev = evaluate(plan, ctx, scenario)
    return {"objective_try": ev.objective_try,
            "breakdown": ev.breakdown, "metrics": ev.metrics}


def _employee_name(scenario: Scenario, ref: str | None) -> str | None:
    """Events may name a person by staff record id or by display name."""
    if ref and ref in scenario.emp_index:
        return scenario.employees[scenario.emp_index[ref]].name
    return ref


# ----------------------------------------------------------------- endpoints
@app.get("/health")
def health() -> dict:
    return {"status": "ok", "solver": PRODUCT_SOLVER,
            "llm": "mock" if not os.environ.get("ANTHROPIC_API_KEY") else "configured"}


@app.get("/sample")
async def sample(user: PBUser = Depends(require_user)) -> dict:
    """The bundled beach club in the app's shape, for seeding a business."""
    return sample_data()


@app.post("/solve")
async def solve(req: SolveRequest, user: PBUser = Depends(require_manager)):
    if req.method != PRODUCT_SOLVER:
        raise HTTPException(
            status_code=400,
            detail=f"the service offers only {PRODUCT_SOLVER!r}; "
                   "comparison methods run in the notebook")
    scenario = scenario_for(req, user)
    _check_solve_limit(user)
    from shiftplanner.solvers import get_solver

    solver = get_solver(PRODUCT_SOLVER)
    params = _solver_params(solver, req.params)
    ctx = _build_ctx(req.week, scenario)
    plan, info = solver.solve(ctx, scenario, seed=req.seed, **params)
    ev = evaluate(plan, ctx, scenario)
    return {
        "plan": plan.to_dict(scenario, ctx.week_start),
        "evaluation": {"objective_try": ev.objective_try,
                       "breakdown": ev.breakdown, "metrics": ev.metrics},
        "violations": [v.to_dict() for v in (ev.violations or [])],
        "solver_info": {"solver": info.solver, "runtime_s": info.runtime_s,
                        "status": info.status},
    }


@app.post("/validate")
async def validate_plan(req: ValidateRequest, user: PBUser = Depends(require_user)):
    scenario = scenario_for(req, user)
    week = req.week or WeekContextIn(week_start=req.week_start)
    ctx = _build_ctx(week, scenario)
    plan = _parse_plan(PlanIn(week_start=req.week_start, assignments=req.assignments), scenario)
    violations = validate(plan, ctx, scenario)
    return {"violations": [v.to_dict() for v in violations],
            "n_violations": len(violations),
            "evaluation": _evaluation(plan, ctx, scenario)}


@app.post("/fatigue")
async def fatigue(req: ValidateRequest, user: PBUser = Depends(require_user)):
    scenario = scenario_for(req, user)
    week = req.week or WeekContextIn(week_start=req.week_start)
    ctx = _build_ctx(week, scenario)
    plan = _parse_plan(req, scenario)
    return {"fatigue": [asdict(row) for row in score_plan(plan, ctx, scenario)]}


@app.post("/repair")
async def repair(req: RepairRequest, user: PBUser = Depends(require_manager)):
    scenario = scenario_for(req, user)
    _check_solve_limit(user)
    ctx = _build_ctx(req.week, scenario)
    plan = _parse_plan(req.plan, scenario)
    ev_dict = {
        "kind": req.event.get("kind", "personal"),
        "day": int(req.event.get("day", 0)),
        "arrive_day": int(req.event.get("arrive_day", 0)),
        "arrive_hour": int(req.event.get("arrive_hour", 21)),
        "employee": _employee_name(scenario, req.event.get("employee")),
        "counterpart": _employee_name(scenario, req.event.get("counterpart")),
        "message": (req.event.get("message") or "")[:500],
        "other_day": req.event.get("other_day"),
    }
    disruption = Disruption(**ev_dict)
    out = repair_for_event(plan, ctx, scenario, disruption, seed=req.event.get("seed", 0))
    return {
        "plan": out.plan.to_dict(scenario, ctx.week_start),
        "diff": out.diff,
        "n_changed": out.n_changed,
        "accepted": out.accepted,
        "violations": [v.to_dict() for v in out.violations],
        # scored against the week as sent, not the repair's own bookkeeping
        "evaluation": _evaluation(out.plan, _build_ctx(req.week, scenario), scenario),
    }


@app.post("/parse-request")
async def parse_request(req: ParseRequest, user: PBUser = Depends(require_user)):
    scenario = scenario_for(req, user)
    llm = get_llm(user, scenario)
    try:
        pr = parse_message(req.message, req.sender, req.sent_at, scenario, llm,
                           lang=req.lang)
    except LLMError as exc:
        raise HTTPException(status_code=503, detail=f"LLM unavailable: {exc}")
    d = pr.to_dict()
    d.pop("raw_text", None)  # do not echo message text back into logs
    return d


@app.post("/explain")
async def explain(req: ExplainRequest, user: PBUser = Depends(require_user)):
    scenario = scenario_for(req, user)
    llm = get_llm(user, scenario)
    res = explain_facts(req.facts, scenario, llm, lang=req.lang)
    return {"text": res.text, "used_template_fallback": res.used_template_fallback}


@app.post("/agent")
async def agent(req: AgentRequest, user: PBUser = Depends(require_manager)):
    scenario = scenario_for(req, user)
    ctx = _build_ctx(req.week, scenario)
    plan = _parse_plan(req.plan, scenario)
    llm = get_llm(user, scenario)
    reply = run_agent(req.question, AgentContext(scenario, ctx, plan), llm,
                      today=date.today())
    return {"answer": reply.answer, "proposed_action": reply.proposed_action}
