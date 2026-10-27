"""Sunucusuz motor demosu: bir hafta planla, aksaklık gel, onar, açıkla.

Çalıştırma (Özcan):  vardiya-test klasöründeki demo_engine.bat
veya doğrudan:
    engine/.venv/Scripts/python scripts/demo_engine.py
"""
from __future__ import annotations

import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine" / "src"))

from datetime import datetime  # noqa: E402

from shiftplanner.evaluate import evaluate  # noqa: E402
from shiftplanner.llm.explain import build_repair_facts, explain_facts  # noqa: E402
from shiftplanner.llm.mock import MockLLM  # noqa: E402
from shiftplanner.llm.parse import parse_message  # noqa: E402
from shiftplanner.repair import repair_for_event  # noqa: E402
from shiftplanner.rules import violation_counts  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import Disruption, generate_week, run_today_practice  # noqa: E402
from shiftplanner.solvers import ga, greedy  # noqa: E402

LINE = "=" * 64


def main() -> None:
    scenario = load_scenario()
    mock = MockLLM()

    print(LINE)
    print("VARDİYA MOTOR DEMOSU — anahtar gerektirmez, deterministik")
    print(LINE)

    st = generate_week(scenario, seed=10003)
    print(f"\n1) Hafta: {st.ctx.week_start}  "
          f"etkinlik geceleri: {st.ctx.event_nights or 'yok'}")
    print("   Gelen mesajlar:")
    for ev in st.disruptions:
        print(f"   - [{ev.kind:8s}] {ev.message}")

    print("\n2) BUGÜNKÜ UYGULAMA (Excel + WhatsApp):")
    res = run_today_practice(st, scenario)
    m = res.evaluation.metrics
    print(f"   yasal ihlal: {m['legal_violations']:.0f}   "
          f"kayıt dışı fazla mesai: {m['unrecorded_overtime_hours']:.0f} sa   "
          f"eksik personel: {m['understaffed_hours']:.0f} sa   "
          f"en kötü hafta: {m['max_weekly_hours']:.0f} sa")

    print("\n3) PLANLAMA (aynı hafta):")
    g_plan, _ = greedy.solve(st.ctx, scenario, seed=3)
    g_ev = evaluate(g_plan, st.ctx, scenario, collect_violations=False)
    t0 = time.perf_counter()
    ga_plan, ga_info = ga.solve(st.ctx, scenario, seed=3)
    dt = time.perf_counter() - t0
    ga_ev = evaluate(ga_plan, st.ctx, scenario, collect_violations=False)
    print(f"   açgözlü : {g_ev.objective_try:>12,.0f} TL/hafta  "
          f"(ihlal {g_ev.metrics['n_hard_violations']})")
    print(f"   GA      : {ga_ev.objective_try:>12,.0f} TL/hafta  "
          f"(ihlal {ga_ev.metrics['n_hard_violations']}, {dt:.1f} sn, "
          f"{ga_info.iterations} nesil)")

    print("\n4) AKSAKLIK GELİYOR — LLM anlar, GA onarır, denetçi onaylar:")
    ev = next((e for e in st.disruptions if e.kind == "personal"), None)
    if ev is None:
        ev = Disruption("personal", 3, 2, 21, "Buse", None, "yarın gelemiyorum")
    sent_at = datetime(2026, 7, 13 + ev.arrive_day, ev.arrive_hour, 0)
    pr = parse_message(ev.message, ev.employee or "Buse", sent_at, scenario, mock)
    print(f"   mesaj : \"{ev.message}\"")
    print(f"   çözümleme: niyet={pr.intent}  kişi={pr.employee}  "
          f"tarih={pr.resolved_dates[0] if pr.resolved_dates else '-'}  "
          f"vardiya={pr.shift or '-'}")
    if pr.needs_clarification:
        print(f"   netleştirme sorusu: {pr.clarification_question}")

    out = repair_for_event(ga_plan, st.ctx, scenario, ev, seed=42)
    print(f"   onarım : {out.n_changed} atama değişti, "
          f"denetçi: {'TEMİZ ✓' if out.accepted else 'İHLAL VAR ✗'}")
    for d in out.diff[:6]:
        print(f"     - {d['employee']}, gün {d['day'] + 1}: {d['from']} -> {d['to']}")
    vc = violation_counts(out.plan, st.ctx, scenario)
    print(f"   yeni planda kalan sert ihlal: {sum(vc.values())}")

    expl = explain_facts(build_repair_facts(out, scenario), scenario, mock)
    print(f"\n5) AÇIKLAMA ({expl.source}):")
    print(f"   \"{expl.text}\"")

    print("\n" + LINE)
    print("Bitti. Sunucu kullanan parçalar (giriş, canlı veri, gerçek LLM)")
    print("sunucu kurulduktan sonra çalışır (kurulum henüz yapılmadı).")
    print(LINE)


if __name__ == "__main__":
    main()
