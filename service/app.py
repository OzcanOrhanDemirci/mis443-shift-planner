"""Stateless FastAPI wrapper around the shiftplanner engine (plan §10).

Auth: every call (except /health) carries `Authorization: Bearer <PocketBase
token>`; the token is verified against PocketBase's auth-refresh endpoint and
cached for 60 s. PB_URL comes from env. No tokens or message texts are ever
logged. Rate limits: 60 solves/user/hour, 50 LLM calls/user/day, 300 global
LLM calls/day -> HTTP 429 with a readable message.
"""
from __future__ import annotations

import os
import time
from collections import defaultdict
from datetime import date, datetime, timedelta
from typing import Any

import httpx
from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from shiftplanner import calendar as cal
from shiftplanner.evaluate import evaluate
from shiftplanner.llm.agent import run_agent
from shiftplanner.llm.client import LLMClient, LLMError
from shiftplanner.llm.explain import explain_facts
from shiftplanner.llm.mock import MockLLM
from shiftplanner.llm.parse import parse_message
from shiftplanner.llm.tools import AgentContext
from shiftplanner.plan import Plan, WeekContext, make_context
from shiftplanner.repair import repair_for_event
from shiftplanner.rules import validate
from shiftplanner.scenario import load_scenario
from shiftplanner.simulator import Disruption

app = FastAPI(title="shiftplanner-engine", version="0.1.0")

PB_URL = os.environ.get("PB_URL", "http://127.0.0.1:8090")
AUTH_CACHE_S = 60
MAX_BODY_BYTES = 1_000_000
SOLVE_PER_USER_HOUR = 60
LLM_PER_USER_DAY = 50
LLM_GLOBAL_DAY = 300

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
        "role": record.get("role", "employee"),
        "business": record.get("business"),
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
        raise HTTPException(status_code=429, detail="solve limit reached (60/hour)")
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


def get_llm(user: PBUser) -> LLMClient:
    """Live LLM when configured, MockLLM otherwise; budget-gated."""
    _check_llm_budget(user)
    if os.environ.get("LLM_API_KEY"):
        return LLMClient(mode=os.environ.get("LLM_MODE", "replay"))
    mock = MockLLM()
    mock.bind_scenario(load_scenario())
    return mock


@app.middleware("http")
async def body_limit(request: Request, call_next):
    if request.method == "POST":
        cl = int(request.headers.get("content-length", 0))
        if cl > MAX_BODY_BYTES:
            return JSONResponse(status_code=413, content={"detail": "body too large"})
    return await call_next(request)


# ------------------------------------------------------------------- schemas
class WeekContextIn(BaseModel):
    week_start: date
    event_nights: dict[int, int] = Field(default_factory=dict)
    approved_leaves: dict[str, list[int]] = Field(default_factory=dict)
    season_ot_so_far: dict[str, float] = Field(default_factory=dict)
    prev_tail: dict[str, list[int]] | None = None


class SolveRequest(BaseModel):
    week: WeekContextIn
    method: str = "ga"
    seed: int = 0
    time_limit_s: float | None = None
    params: dict[str, Any] = Field(default_factory=dict)


class PlanIn(BaseModel):
    week_start: date
    assignments: list[dict]


class RepairRequest(BaseModel):
    week: WeekContextIn
    plan: PlanIn
    event: dict  # kind, day, arrive_day, arrive_hour, employee, counterpart, other_day, message


class ParseRequest(BaseModel):
    message: str = Field(max_length=1000)
    sender: str
    sent_at: datetime


class ExplainRequest(BaseModel):
    facts: dict


class AgentRequest(BaseModel):
    question: str = Field(max_length=1000)
    plan: PlanIn
    week: WeekContextIn


# ----------------------------------------------------------------- endpoints
@app.get("/health")
def health() -> dict:
    return {"status": "ok", "llm": "mock" if not os.environ.get("LLM_API_KEY") else "configured"}


def _build_ctx(w: WeekContextIn, scenario) -> WeekContext:
    import numpy as np

    rng = np.random.default_rng(0)
    ctx = make_context(scenario, w.week_start, rng,
                       event_nights={int(k): v for k, v in w.event_nights.items()})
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


@app.post("/solve")
async def solve(req: SolveRequest, user: PBUser = Depends(require_manager)):
    _check_solve_limit(user)
    from shiftplanner.solvers import get_solver

    scenario = load_scenario()
    ctx = _build_ctx(req.week, scenario)
    params = dict(req.params)
    if req.time_limit_s and req.method == "cpsat":
        params["time_limit_s"] = req.time_limit_s
    try:
        solver = get_solver(req.method)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))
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
async def validate_plan(plan_in: PlanIn, user: PBUser = Depends(require_user)):
    scenario = load_scenario()
    ctx = _build_ctx_from_plan(plan_in, scenario)
    try:
        plan = Plan.from_dict(plan_in.model_dump(), scenario)
    except (ValueError, KeyError) as exc:
        raise HTTPException(status_code=422, detail=f"unparseable plan: {exc}")
    return {"violations": [v.to_dict() for v in validate(plan, ctx, scenario)],
            "n_violations": len(validate(plan, ctx, scenario))}


@app.post("/repair")
async def repair(req: RepairRequest, user: PBUser = Depends(require_manager)):
    _check_solve_limit(user)
    scenario = load_scenario()
    ctx = _build_ctx(req.week, scenario)
    try:
        plan = Plan.from_dict(req.plan.model_dump(), scenario)
    except (ValueError, KeyError) as exc:
        raise HTTPException(status_code=422, detail=f"unparseable plan: {exc}")
    ev_dict = {
        "kind": req.event.get("kind", "personal"),
        "day": int(req.event.get("day", 0)),
        "arrive_day": int(req.event.get("arrive_day", 0)),
        "arrive_hour": int(req.event.get("arrive_hour", 21)),
        "employee": req.event.get("employee"),
        "counterpart": req.event.get("counterpart"),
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
    }


@app.post("/parse-request")
async def parse_request(req: ParseRequest, user: PBUser = Depends(require_user)):
    scenario = load_scenario()
    llm = get_llm(user)
    try:
        pr = parse_message(req.message, req.sender, req.sent_at, scenario, llm)
    except LLMError as exc:
        raise HTTPException(status_code=503, detail=f"LLM unavailable: {exc}")
    d = pr.to_dict()
    d.pop("raw_text", None)  # do not echo message text back into logs
    return d


@app.post("/explain")
async def explain(req: ExplainRequest, user: PBUser = Depends(require_user)):
    scenario = load_scenario()
    llm = get_llm(user)
    res = explain_facts(req.facts, scenario, llm)
    return {"text": res.text, "used_template_fallback": res.used_template_fallback}


@app.post("/agent")
async def agent(req: AgentRequest, user: PBUser = Depends(require_manager)):
    scenario = load_scenario()
    ctx = _build_ctx(req.week, scenario)
    try:
        plan = Plan.from_dict(req.plan.model_dump(), scenario)
    except (ValueError, KeyError) as exc:
        raise HTTPException(status_code=422, detail=f"unparseable plan: {exc}")
    llm = get_llm(user)
    reply = run_agent(req.question, AgentContext(scenario, ctx, plan), llm)
    return {"answer": reply.answer, "proposed_action": reply.proposed_action}


def _build_ctx_from_plan(plan_in: PlanIn, scenario) -> WeekContext:
    rng = __import__("numpy").random.default_rng(0)
    return make_context(scenario, plan_in.week_start, rng, event_nights={})
