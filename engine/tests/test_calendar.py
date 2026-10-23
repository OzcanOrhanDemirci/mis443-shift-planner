from __future__ import annotations

from datetime import date, timedelta

import numpy as np
import pytest

from shiftplanner import calendar as cal
from shiftplanner.scenario import load_scenario


def test_season_week_starts(scenario):
    starts = cal.season_week_starts(scenario)
    assert len(starts) == 18
    assert starts[0] == date(2026, 6, 1)
    assert starts[-1] == date(2026, 9, 28)
    assert all(ws.weekday() == 0 for ws in starts)


def test_day_types_2026(scenario):
    infos = {d.date: d for d in cal.day_infos_for_week(date(2026, 7, 13), scenario)}
    assert infos[date(2026, 7, 13)].day_type == "weekday"
    assert infos[date(2026, 7, 15)].day_type == "special"  # Wednesday
    assert infos[date(2026, 7, 18)].day_type == "weekend"  # Saturday
    # partial final week: only Mon-Wed in season
    last = cal.day_infos_for_week(date(2026, 9, 28), scenario)
    assert [d.in_season for d in last] == [True, True, True, False, False, False, False]
    assert all(d.peak for d in cal.day_infos_for_week(date(2026, 7, 13), scenario))
    assert not any(d.peak for d in cal.day_infos_for_week(date(2026, 6, 8), scenario))


def test_demand_blocks(scenario):
    day = cal.make_day_info(date(2026, 6, 10), scenario)  # plain Wednesday
    dem = cal.demand_for_day(day, scenario)
    am0, am1 = scenario.blocks["AM"]
    pk0, pk1 = scenario.blocks["PEAK"]
    pm0, pm1 = scenario.blocks["PM"]
    cash = scenario.pos_index["CASH"]
    assert dem[cash, am0] == 1 and dem[cash, am1 - 1] == 1      # S only
    assert dem[cash, pk0] == 2 and dem[cash, pk1 - 1] == 2      # S+A
    assert dem[cash, pm0] == 1 and dem[cash, pm1 - 1] == 1      # A only
    kitchen = scenario.pos_index["KITCHEN"]
    assert dem[kitchen, pk0] == 3


def test_peak_add(scenario):
    low = cal.demand_for_day(cal.make_day_info(date(2026, 6, 10), scenario), scenario)
    peak_weekday = cal.demand_for_day(cal.make_day_info(date(2026, 7, 13), scenario), scenario)
    special = cal.demand_for_day(cal.make_day_info(date(2026, 7, 15), scenario), scenario)
    fm = scenario.pos_index["FLOOR_MID"]
    fl = scenario.pos_index["FLOOR_LOW"]
    pm0 = scenario.blocks["PM"][0]
    assert low[fm, pm0] == 2 and peak_weekday[fm, pm0] == 3   # weekday evening +1 in Jul/Aug
    # FLOOR_MID add is weekday-only: on the special day (Wed Jul 15) evening stays 1
    assert special[fm, pm0] == 1
    # FLOOR_LOW add covers weekend+special mornings in peak: 2 + 1; plain weekday stays 1
    assert peak_weekday[fl, 0] == 1
    assert special[fl, 0] == 3


def test_out_of_season_demand_zero(scenario):
    day = cal.make_day_info(date(2026, 10, 1), scenario)
    dem = cal.demand_for_day(day, scenario)
    assert dem.sum() == 0


def test_event_nights_deterministic_and_restricted(scenario):
    rng1 = np.random.Generator(np.random.PCG64(42))
    rng2 = np.random.Generator(np.random.PCG64(42))
    n1 = cal.generate_event_nights(date(2026, 8, 17), scenario, rng1)
    n2 = cal.generate_event_nights(date(2026, 8, 17), scenario, rng2)
    assert n1 == n2
    assert all(n.weekday() == 5 for n in n1)
    # A Saturday whose next day is the special Aug 30 must never host an event
    for seed in range(50):
        rng = np.random.Generator(np.random.PCG64(seed))
        nights = cal.generate_event_nights(date(2026, 8, 24), scenario, rng)
        assert date(2026, 8, 29) not in nights
    # and event nights do occur on unrestricted peak Saturdays
    seen = 0
    for seed in range(50):
        rng = np.random.Generator(np.random.PCG64(seed))
        seen += len(cal.generate_event_nights(date(2026, 7, 13), scenario, rng))
    assert seen > 0


def test_weekly_totals_june(scenario):
    days = cal.day_infos_for_week(date(2026, 6, 8), scenario)
    totals = cal.weekly_demand_totals(days, scenario)
    assert totals["CASH"] == 14       # 2/day
    assert totals["KITCHEN"] == 21    # 3/day
    assert totals["GROUNDS"] == 14
    assert totals["SECURITY"] == 7
    # FLOOR_MID: weekday 3 x5 + weekend 2 x2 = 19
    assert totals["FLOOR_MID"] == 19
    # FLOOR_LOW: weekday 2 x5 + weekend 3 x2 = 16
    assert totals["FLOOR_LOW"] == 16


def test_supply_by_position(scenario):
    supply = cal.weekly_supply_by_position(scenario)
    assert supply["CASH"] == 12       # 2 cashiers x 6
    assert supply["KITCHEN"] == 24    # 4 cooks x 6
    assert supply["GROUNDS"] == 18    # 2 groundskeepers + Ramazan (help) x 6
    assert supply["SECURITY"] == 6
    assert supply["OFFICE"] == 6
