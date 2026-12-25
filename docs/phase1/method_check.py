"""Checks the Phase 1 proposals with made-up numbers. Not app code.

Run: python3 docs/phase1/method_check.py
Everyone below is invented. Sources for each constant are in methods.md.
"""
import math
import random
from statistics import median

# ---------------------------------------------------------------- Health Age
YEAR = math.log(1.10)  # death risk rises about 10% per year of age (Spiegelhalter 2016)
MIDS = (25, 35, 45, 55, 65, 75)
FRIEND = {  # VO2 max 5th, 50th, 95th percentile by decade (Kaminsky 2015)
    "M": ((29.0, 48.0, 66.3), (27.2, 42.4, 59.8), (24.2, 37.8, 55.6), (20.9, 32.6, 50.7), (17.4, 28.2, 43.0), (16.3, 24.4, 39.7)),
    "F": ((21.7, 37.6, 56.0), (19.0, 30.2, 45.8), (17.0, 26.7, 41.7), (16.0, 23.4, 35.9), (13.4, 20.0, 29.4), (13.1, 18.3, 24.1)),
}
PULSE = {"M": ((30, 69), (50, 68), (70, 67), (85, 68)), "F": ((30, 74), (50, 71), (70, 70), (85, 71))}
WEARABLE_OFFSET = 65.5 - 72.0  # wrist-worn mean (Quer 2020) less seated-pulse adult mean (NHANES)
KEEP_VO2, KEEP_RHR, KEEP_SLEEP = 0.75, 0.50, 0.50  # share of each effect kept, for overlap


def interp(points, x):
    points = sorted(points)
    if x <= points[0][0]:
        return points[0][1]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return points[-1][1]


def health_age(sex, age, vo2, rhr, sleep_h):
    lo, mid, hi = (interp(list(zip(MIDS, [row[k] for row in FRIEND[sex]])), age) for k in range(3))
    mets = (min(max(vo2, lo), hi) - mid) / 3.5
    fitness = KEEP_VO2 * mets * math.log(0.86) / YEAR
    ref = interp(PULSE[sex], age) + WEARABLE_OFFSET
    pulse = KEEP_RHR * (min(max(rhr, 45), 100) - ref) / 10 * math.log(1.09) / YEAR
    sleep = KEEP_SLEEP * max(0.0, 7 - max(sleep_h, 4)) * math.log(1.06) / YEAR
    # 80% range from device error: watch VO2 max SD of difference 6.2 mL/kg/min, resting HR about 4 bpm
    sd = math.hypot(KEEP_VO2 * 6.2 / 3.5 * math.log(0.86) / YEAR, KEEP_RHR * 0.4 * math.log(1.09) / YEAR)
    return fitness, pulse, sleep, fitness + pulse + sleep, 1.28 * sd


# -------------------------------------------------------------- Trend engine
COVER = {3: 3, 7: 5, 14: 9, 30: 18, 90: 54, 365: 219}


# Strictness for (early, likely, established), set by simulation so that when nothing has
# changed about 6%, 1% and under 0.5% of comparisons are labelled.
CUT = {3: (3.9, None, None), 7: (3.5, 5.9, None), 14: (3.0, 4.5, None), 30: (2.8, 4.0, 4.6), 90: (2.7, 3.7, 4.2), 365: (2.6, 3.6, 4.1)}


def typical(values):
    """Average after dropping the highest and lowest fifth, so odd days cannot distort it."""
    v = sorted(values)
    g = int(len(v) * 0.2)
    v = v[g:len(v) - g] if g else v
    return sum(v) / len(v)


def strength(now, before, smallest, period):
    """Returns (difference, z) or None when there is not enough data."""
    a, b = [v for v in now if v is not None], [v for v in before if v is not None]
    if len(a) < COVER[period] or len(b) < COVER[period]:
        return None
    ma, mb = typical(a), typical(b)
    resid = [v - ma for v in a] + [v - mb for v in b]
    noise = max(1.4826 * median([abs(r) for r in resid]), smallest / 2)
    return ma - mb, abs(ma - mb) / (noise * math.sqrt(1 / len(a) + 1 / len(b)))


def compare(now, before, smallest, period, k=1.0):
    """Compare two equal periods. None marks a missing day. k scales strictness."""
    found = strength(now, before, smallest, period)
    if found is None:
        return "not enough data"
    diff, z = found
    size, (early, likely, established) = abs(diff) / smallest, CUT[period]
    if established and size >= k and z >= established * k:
        a = [v for v in now if v is not None]
        half, mb = len(a) // 2, typical([v for v in before if v is not None])
        if all((typical(h) - mb) * diff > 0 for h in (a[:half], a[half:])):
            return "established"
    if likely and size >= k and z >= likely * k:
        return "likely"
    if size >= 0.5 * k and z >= early * k:
        return "early"
    return "steady"


def series(n, sd, rho, shift_at=None, shift=0.0, missing=0.1, odd=0.0):
    out, e = [], random.gauss(0, sd)
    for i in range(n):  # oldest first
        e = rho * e + random.gauss(0, sd * math.sqrt(1 - rho * rho))
        extra = random.gauss(0, 3 * sd) if random.random() < odd else 0  # the occasional odd day
        out.append(None if random.random() < missing else e + extra + (shift if shift_at is not None and i >= shift_at else 0))
    return out


def rates(period, shift, sd=0.75, smallest=0.33, runs=1500, k=1.0, odd=0.05):
    count = dict.fromkeys(("early", "likely", "established", "steady", "not enough data"), 0)
    for _ in range(runs):
        s = series(2 * period, sd, 0.3, period, shift, odd=odd)
        count[compare(s[period:], s[:period], smallest, period, k)] += 1
    usable = runs - count["not enough data"]
    return {name: 100 * count[name] / max(1, usable) for name in ("early", "likely", "established")}


if __name__ == "__main__":
    random.seed(7)
    print("HEALTH AGE, invented people (years; minus means younger)")
    print(f"{'person':34}{'fitness':>9}{'pulse':>8}{'sleep':>8}{'total':>8}{'range':>14}")
    people = (
        ("M 45, all at reference", "M", 45, 37.8, 61.8, 7.5),
        ("M 45, fitter, pulse 54", "M", 45, 46.0, 54, 7.3),
        ("M 45, unfit, pulse 76, 6 h sleep", "M", 45, 28.0, 76, 6.0),
        ("F 35, fitter, pulse 58", "F", 35, 38.0, 58, 7.6),
        ("F 60, average fitness, 6 h sleep", "F", 60, 21.7, 66, 6.0),
        ("M 30, top fitness (capped)", "M", 30, 75.0, 44, 8.0),
        ("M 45, watch reads VO2 6 too low", "M", 45, 31.8, 61.8, 7.5),
    )
    for name, *args in people:
        f, p, s, total, r = health_age(*args)
        print(f"{name:34}{f:9.1f}{p:8.1f}{s:8.1f}{total:8.1f}{total - r:7.1f} to {total + r:.1f}")
    for k, label in ((1.0, "Standard"), (1.3, "Relaxed"), (0.75, "Nitpicky")):
        print(f"\nTREND ENGINE, {label}: % of comparisons given each label")
        print("sleep-like data, nightly spread 45 min, smallest meaningful change 20 min")
        print(f"{'period':>7} | {'nothing changed':^27} | {'real change of 40 min':^27}")
        print(f"{'days':>7} | {'early':>8}{'likely':>8}{'estab.':>9}   | {'early':>8}{'likely':>8}{'estab.':>9}")
        for period in COVER:
            runs = 1500 if period < 90 else 500
            a, b = rates(period, 0, k=k, runs=runs), rates(period, 0.67, k=k, runs=runs)
            print(f"{period:7} | {a['early']:8.1f}{a['likely']:8.1f}{a['established']:9.1f}   | {b['early']:8.1f}{b['likely']:8.1f}{b['established']:9.1f}")
