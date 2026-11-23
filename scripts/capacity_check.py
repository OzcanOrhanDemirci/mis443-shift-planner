"""Capacity check (plan §4.5): supply vs demand per day and position.

Prints, for representative weeks (shoulder, peak with a special day, peak,
late season):
  * per-day-type demand table (S/A with PEAK = S+A) and eligible headcount,
  * weekly person-shift balance per position,
  * staffing-group lower bounds (owner-at-the-till shifts, unavoidably open
    positions, kitchen group slack, pool load),
  * the night watch: nights to hold vs the watchman's nights; the rest are
    nights the owner sleeps on site.

Exit code 0 if the aggregate supply covers aggregate demand, 1 otherwise.
"""
from __future__ import annotations

import sys
from datetime import date, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine" / "src"))

from shiftplanner import calendar as cal  # noqa: E402
from shiftplanner.scenario import Scenario, load_scenario  # noqa: E402

POOL_POSITIONS = ("FLOOR_MID", "FLOOR_LOW", "RUNNER")

# Staffing groups by employee role (scenario-specific, mirrors §4.5).
GROUP_ROLES = {
    "kitchen_group": ("COOK", "DISHWASHER", "BARTENDER"),
    "cashiers": ("CASHIER",),
    "grounds": ("GROUNDS",),
    "security": ("SECURITY",),
    "office": ("HR",),
    "restaurant": ("RESTAURANT_WAITER",),
    "host": ("HOST",),
    "pool": ("POOL",),
}


def group_employees(scenario: Scenario, roles: tuple[str, ...]):
    return tuple(e for e in scenario.planned_employees if e.role in roles)


def day_positions(scenario: Scenario) -> tuple[str, ...]:
    """Positions staffed on the day shifts (the night watch is separate)."""
    watch = scenario.night_watch["position"] if scenario.night_watch else None
    return tuple(p for p in scenario.positions if p != watch)


def day_staff(scenario: Scenario):
    return tuple(e for e in scenario.planned_employees if not e.has_tag("night_only"))


def eligible_count(scenario: Scenario, position: str) -> int:
    return sum(1 for e in scenario.planned_employees if position in e.positions)


def print_day_type_table(scenario: Scenario) -> None:
    print("Per-day demand (S/A, PEAK=S+A) and eligible planned headcount")
    header = f"  {'position':<12}{'weekday':>12}{'weekend':>12}{'special':>12}{'elig':>6}"
    print(header)
    print("  " + "-" * (len(header) - 2))
    for p in day_positions(scenario):
        cells = []
        for dt in ("weekday", "weekend", "special"):
            s, a = scenario.demand[dt][p]
            cells.append(f"{s}/{a} ({s + a})")
        print(
            f"  {p:<12}{cells[0]:>12}{cells[1]:>12}{cells[2]:>12}"
            f"{eligible_count(scenario, p):>6}"
        )


def print_week_balance(scenario: Scenario, week_start) -> None:
    days = cal.day_infos_for_week(week_start, scenario)
    tags = []
    for d in days:
        tag = d.day_type[:3]
        if d.peak:
            tag += "+peak"
        tags.append(tag)
    print(f"\nWeek {week_start} ({', '.join(tags)})")
    demand = cal.weekly_demand_totals(days, scenario)
    supply = cal.weekly_supply_by_position(scenario)
    total_d = total_s = 0
    print(f"  {'position':<12}{'demand':>8}{'supply':>8}{'margin':>8}")
    for p in day_positions(scenario):
        total_d += demand[p]
        total_s += supply[p]
        print(f"  {p:<12}{demand[p]:>8}{supply[p]:>8}{supply[p] - demand[p]:>8}")
    print(f"  {'TOTAL':<12}{total_d:>8}{total_s:>8}{total_s - total_d:>8}")
    return demand


def print_group_bounds(scenario: Scenario, demand: dict[str, int]) -> None:
    print("\nStaffing-group lower bounds (tightest week above)")

    cash_supply = 6 * len(group_employees(scenario, GROUP_ROLES["cashiers"]))
    owner_needed = max(0, demand["CASH"] - cash_supply)
    print(
        f"  CASH: cashier supply {cash_supply} < demand {demand['CASH']} -> "
        f"owner tied to the till >= {owner_needed} shifts/week (his time, not a wage)"
    )

    for pos, label in (("GROUNDS", "grounds"), ("SECURITY", "security"), ("OFFICE", "office")):
        grp = group_employees(scenario, GROUP_ROLES[label])
        supply = 6 * len(grp)
        gap = max(0, demand[pos] - supply)
        note = " -> owner covers accounting" if pos == "OFFICE" and gap else ""
        print(
            f"  {pos}: {label} supply {supply} vs demand {demand[pos]} -> "
            f">= {gap} unavoidably open shifts/week{note}"
        )

    cooks = tuple(e for e in group_employees(scenario, GROUP_ROLES["kitchen_group"])
                  if "KITCHEN" in e.positions)
    kitchen_supply = 6 * len(cooks)
    dish_backup = max(0, demand["DISH"] - 6 * len(group_employees(scenario, GROUP_ROLES["kitchen_group"][1:2])))
    bar_backup = max(0, demand["BAR"] - 6 * len(group_employees(scenario, GROUP_ROLES["kitchen_group"][2:3])))
    kitchen_load = demand["KITCHEN"] + dish_backup + bar_backup
    print(
        f"  kitchen group: {len(cooks)} cooks x 6 = {kitchen_supply} supply vs "
        f"load {demand['KITCHEN']} (KITCHEN) + {dish_backup} (DISH backup on Huseyin's day off) "
        f"+ {bar_backup} (BAR backup on Deniz's day off) = {kitchen_load} -> slack {kitchen_supply - kitchen_load}"
    )

    pool = group_employees(scenario, GROUP_ROLES["pool"])
    pool_supply = 6 * len(pool)
    floor_load = sum(demand[p] for p in POOL_POSITIONS)
    reception_extra = max(0, demand["RECEPTION"] - 6 * len(group_employees(scenario, GROUP_ROLES["host"])))
    restaurant_extra = max(0, demand["RESTAURANT"] - 6 * len(group_employees(scenario, GROUP_ROLES["restaurant"])))
    pool_load = floor_load + reception_extra + restaurant_extra
    print(
        f"  pool: {len(pool)} x 6 = {pool_supply} supply vs load "
        f"{floor_load} (floor) + {reception_extra} (reception backup) "
        f"+ {restaurant_extra} (restaurant backup) = {pool_load} "
        f"-> {'all 10 must work weekends' if pool_load > pool_supply - 4 else 'slack ' + str(pool_supply - pool_load)}"
    )


def print_night_watch(scenario: Scenario) -> None:
    if not scenario.night_watch:
        print("\nNight watch: none in this scenario")
        return
    watchmen = [e for e in scenario.planned_employees if e.has_tag("night_only")]
    nights = 7 * int(scenario.night_watch.get("headcount", 1))
    held = 6 * len(watchmen)
    names = ", ".join(e.name for e in watchmen) or "nobody"
    print(
        f"\nNight watch (21:30-05:00, every night): {nights} nights vs "
        f"{len(watchmen)} watchman ({names}) x 6 = {held} -> the owner sleeps on site "
        f">= {max(0, nights - held)} night(s)/week (his time, not a wage)"
    )


def main() -> int:
    scenario = load_scenario()
    print(f"== Capacity check: {scenario.name} ==")
    weeks = cal.season_week_starts(scenario)
    full = [w for w in weeks if all(
        scenario.season_start <= w + timedelta(days=i) <= scenario.season_end
        for i in range(7)
    )]
    print(f"Season weeks: {len(weeks)} ({len(full)} full + {len(weeks) - len(full)} partial)")

    print_day_type_table(scenario)
    representative = {
        "shoulder (Jun)": weeks[1],
        "peak incl. special Jul 15": date(2026, 7, 13),
        "peak incl. special Aug 30": date(2026, 8, 24),
    }
    tightest = None
    tightest_total = -1
    for label, ws in representative.items():
        print(f"\n--- {label} ---")
        demand = print_week_balance(scenario, ws)
        total = sum(demand[p] for p in day_positions(scenario))
        if total > tightest_total:
            tightest_total = total
            tightest = demand
    print_group_bounds(scenario, tightest)
    print_night_watch(scenario)

    supply_total = 6 * len(day_staff(scenario))
    # By design (plan §4.5): the owner backfills CASH (2) and OFFICE (1);
    # GROUNDS (2) and SECURITY (1) shifts stay knowingly open (low importance).
    owner_backfill = max(0, demand["CASH"] - 6 * len(group_employees(scenario, GROUP_ROLES["cashiers"]))) + max(
        0, demand["OFFICE"] - 6 * len(group_employees(scenario, GROUP_ROLES["office"]))
    )
    structurally_open = max(
        0, demand["GROUNDS"] - 6 * len(group_employees(scenario, GROUP_ROLES["grounds"]))
    ) + max(0, demand["SECURITY"] - 6 * len(group_employees(scenario, GROUP_ROLES["security"])))
    effective_supply = supply_total + owner_backfill
    coverable_demand = tightest_total - structurally_open
    margin = effective_supply - coverable_demand
    print(
        f"\nRaw aggregate: weekly person-shift demand {tightest_total} vs "
        f"day-staff supply {supply_total} ({len(day_staff(scenario))} x 6) -> deficit {tightest_total - supply_total}"
    )
    print(
        f"Structural adjustments: owner backfills {owner_backfill} (CASH/OFFICE), "
        f"{structurally_open} knowingly open (GROUNDS/SECURITY, low importance)"
    )
    print(
        f"Effective: coverable demand {coverable_demand} vs effective supply "
        f"{effective_supply} -> margin {margin} "
        f"({'TIGHT BUT SOLVABLE' if margin >= 0 else 'INFEASIBLE'})"
    )
    return 0 if margin >= 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
