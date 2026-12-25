"""Writes guidelines.md from guidelines.json, so the ranges live in one file only."""
import json
from pathlib import Path

here = Path(__file__).parent
data = json.loads((here.parents[1] / "Packages/HealthCore/Sources/HealthCore/Resources/guidelines.json").read_text())
rules = data["rules"]
none = sum(r["within"].startswith("No guideline") for r in rules)
out = [
    "# Guideline table (draft for approval)", "",
    f"Compiled {data['compiled']}. {len(rules)} entries, {none} with no guideline available. "
    "Generated from `guidelines.json`, which is the only place to edit a range.", "",
    "**Checked** says how far I verified each entry:", "",
    "- **Read:** I read the figure on the publisher's page or in the study.",
    "- **Read, republished copy:** I read it on another organisation's page that repeats the original, because the original site refuses automated reading.",
    "- **Not confirmed:** do not use until someone checks the original.", "",
    "A blank **Slightly** or **Well outside** cell means the source gives no second limit. "
    "For those I propose the app says \"Outside guideline\", because calling it slight or serious would be my invention.", "",
]
for group in dict.fromkeys(r["group"] for r in rules):
    out += [f"## {group}", "", "| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |", "|---|---|---|---|---|---|"]
    notes = []
    for r in (r for r in rules if r["group"] == group):
        source = f"[{r['source']}]({r['url']}), {r['source_date'] or 'undated'}" if r["source"] else ""
        out.append(f"| {r['metric']} | {r['within']} | {r['slightly_outside']} | {r['well_outside']} | {source} | {r['checked']} |")
        if r["note"]:
            notes.append(f"- **{r['metric']}:** {r['note']}")
    out += [""] + (notes + [""] if notes else [])
for key, title, note in (
    ("vo2max_reference", "Cardio fitness reference", "FRIEND registry, 2015, treadmill tests."),
    ("hrv_reference", "HRV reference", "Vively members with an Apple Watch, 2024 to 2026. All-day SDNN."),
    ("resting_heart_rate_reference", "Resting heart rate reference", "Vively members, all wearables, 2024 to 2026. Used in Health Age only; the health range is Healthdirect's 60 to 100."),
):
    v = data[key]
    out += [f"## {title} ({v['unit']})", "", f"{note} Typical values, not health targets. Percentiles by age.", "",
            "| Sex | Age | " + " | ".join(f"{p}th" for p in v["percentiles"]) + " |", "|---|---|" + "---|" * len(v["percentiles"])]
    out += [f"| {sex.title()} | {age} | " + " | ".join(map(str, row)) + " |" for sex, ages in v["values"].items() for age, row in ages.items()]
    out += [""]
w = data["walking_speed_reference"]["values"]
out += ["## Walking speed reference (m/s)", "", "| Age | Men | Women |", "|---|---|---|"]
out += [f"| {age} | {w['men'][age]:.2f} | {w['women'][age]:.2f} |" for age in w["men"]]
(here / "guidelines.md").write_text("\n".join(out) + "\n")
print(len(rules), "entries,", none, "without a guideline")
