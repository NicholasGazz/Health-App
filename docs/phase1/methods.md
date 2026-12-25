# Health Age, Sleep score, Readiness and trend methods

The app follows this page. The code is in `Packages/HealthCore`, with tests. Health Age and the trend engine were first tried in `method_check.py` on invented people and readings, and the false-alarm figures below come from invented data. The Sleep score and Readiness are tested to follow the rules here. Nobody has tested whether they predict anything about you.

## Decisions

| # | Question | Answer |
|---|---|---|
| 1 | May Readiness compare today with your own usual? | **Approved, 25 December 2026.** Healthy ranges still come only from published guidance. |
| 2 | Can Readiness be removed? | **Yes.** It is a card you can remove from any tab, plus one switch in Settings that turns it off everywhere. While it is off, nothing is calculated and no findings mention it. |
| 3 | Should HRV count in Health Age? | **Changed.** It now counts, with a small capped weight. See below. Built this way. |
| 4 | Trend labels are strict, so short timeframes will often say "Steady". | Built this way. Use Nitpicky for the metrics you care about most. |

## 1. Health Age

**What it says:** "Your fitness, pulse and sleep are typical of someone X years younger or older." It is a wellness estimate. It is not a lifespan prediction, a medical result or Apple's figure.

### Method

Across adults, the yearly risk of death rises about 10% with each year of age. A habit or measurement linked to a different risk can therefore be expressed in years: `years = ln(relative risk) / ln(1.10)` ([Spiegelhalter 2016](https://pmc.ncbi.nlm.nih.gov/articles/PMC4974726/)).

| Input | Compared with | Published effect on all-cause death risk | Share kept |
|---|---|---|---|
| Cardio fitness (VO2 max) | Median for age and sex, [FRIEND registry 2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4919021/) | 14% lower per 1 MET (3.5 mL/kg/min) higher ([review](https://pubmed.ncbi.nlm.nih.gov/39271056/)) | 75% |
| Resting heart rate | Median for age and sex from wearables, [Vively members](https://www.vively.com.au/calculators/resting-heart-rate-by-age) | 9% higher per 10 bpm (Zhang 2016, CMAJ) | 50% |
| Sleep duration | 7 hours | 6% higher per hour under 7 ([Yin 2017](https://pubmed.ncbi.nlm.nih.gov/28889101/)) | 50% |
| HRV (all-day Apple Watch SDNN) | Median for age and sex, [Vively members with an Apple Watch](https://www.vively.com.au/calculators/hrv-by-age) | 56% higher in the lowest quarter than in the rest ([Jarczok 2022](https://pubmed.ncbi.nlm.nih.gov/36243195/)) | 25% |

**Avoiding double counting.** Fit people tend to have a lower pulse and sleep better, so adding the full effects would count the same benefit twice. Each effect is reduced by the share shown. The shares are my judgement, not published figures.

**Rules**

- Needs date of birth, sex, a VO2 max reading from the last 90 days, and resting heart rate on 14 of the last 28 days. Without them it shows what is missing and no number.
- Without enough sleep data, sleep is left out and confidence drops.
- HRV needs 21 of the last 60 days. It is left out for men under 30, women under 18 and anyone 70 or over, because no group was published for them.
- HRV is capped at the 10th and 90th percentile, so it can never move the result by more than about 0.9 years.
- Fitness is capped at the 5th and 95th percentile for age, so extreme readings cannot run away.
- Sleeping longer than 7 hours is not penalised. Long sleep is linked to higher risk, but it may be a sign of illness and not a cause.
- Recalculated each Monday. It is always shown with an 80% likely range. If Monday had too little data, today's is shown so you do not wait a week.
- Needs an age of 18 or over.
- Confidence is Medium when all four inputs are present, otherwise Low. It is never High.
- "Which change would help most" recalculates with one realistic change at a time, such as 1 MET more fitness, and shows the difference.

### Results on invented people

| Person | Fitness | Pulse | Sleep | HRV | Health Age difference | Likely range |
|---|---|---|---|---|---|---|
| Man 45, everything at reference | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | −2.7 to +2.7 |
| Man 45, fitter, pulse 54, HRV 50 | −2.8 | −0.2 | 0.0 | −0.5 | −3.5 | −6.2 to −0.8 |
| Man 45, unfit, pulse 76, 6 h sleep, HRV 30 | +3.3 | +0.8 | +0.3 | +0.7 | +5.1 | +2.4 to +7.8 |
| Woman 35, fitter, pulse 58, HRV 50 | −2.6 | −0.2 | 0.0 | −0.4 | −3.3 | −6.0 to −0.6 |
| Woman 60, average fitness, 6 h sleep, HRV 31 | 0.0 | +0.1 | +0.3 | 0.0 | +0.5 | −2.2 to +3.2 |
| Man 30, very fit, HRV 90 (both capped) | −6.1 | −0.5 | 0.0 | −0.9 | −7.5 | −10.2 to −4.8 |

### Weak points

1. **Watch fitness readings are the biggest problem.** In a [30-person test](https://pubmed.ncbi.nlm.nih.gov/40373042/), Apple Watch read VO2 max about 6 mL/kg/min too low on average. That alone would add about 2 years. I do not correct for it, because one small study is not enough to base a correction on, but the page must say so. The likely range covers random error, not this bias.
2. **It leaves out smoking, blood pressure, cholesterol, diabetes and weight**, which matter a great deal.
3. **Links are not causes.** The studies follow populations. Changing one number does not guarantee the matching change in risk.
4. **Reference people are not average.** The fitness group are US volunteers. Vively members are Australians who chose to join a health company, are probably healthier than most, and their figures are not peer reviewed. This makes the result slightly harsh.
5. **It is mostly a fitness score.** Pulse, sleep and HRV usually move it by less than a year each.
6. **HRV is the weakest input.** The risk studies used short heart recordings and mostly a different HRV measure (RMSSD). I turned "lowest quarter against the rest" into a sliding scale by assuming a normal spread, then kept a quarter of it.

### Why HRV has a small weight, and regularity has none

- **HRV:** the first draft left it out because I had found no typical values for the kind of HRV Apple Watch records. Vively now publishes them by age and sex, from 3,229 Apple Watch wearers. That makes a fair comparison possible. The weight stays small because watch readings are off by about [29%](https://pubmed.ncbi.nlm.nih.gov/39409260/) each and HRV overlaps with fitness and pulse. All-day HRV is used, not overnight, because that is what the published figures describe. If iOS 27's RMSSD readings get an Apple Watch reference, this can improve.
- **Sleep regularity:** the evidence is strong ([Windred 2024](https://pubmed.ncbi.nlm.nih.gov/37738616/), Cribb 2023), but two papers using the same group of people report quite different score scales. A watch-based score cannot be placed on either reliably. It counts in the Sleep score instead.

## 2. Sleep score (0 to 100, nightly)

| Part | Points | Full points | No points | Basis |
|---|---|---|---|---|
| Duration | 45 | 7 to 9 h (7 to 8 h from 65) | 4 h or less, or 12 h or more | Australian guideline |
| Regularity | 35 | Bed and wake times within 30 min of your two-week typical | 2 h or more away | [National Sleep Foundation consensus 2023](https://pubmed.ncbi.nlm.nih.gov/37684151/) says it matters, but gives no cut-off |
| Continuity | 20 | Awake 20 min or less | Awake 90 min or more | National Sleep Foundation 2017 |

Points fall in a straight line between the two ends. Regularity averages how far your bed time and wake time each were from usual.

The first proposal also used sleep efficiency. It was dropped because it is worked out from the same time awake, so it would count the same thing twice.

**Weak points:** the full-point limits for duration and continuity are published. The points split, the zero-point limits and both regularity limits are my judgement. Watches tend to miss time awake, so continuity gets the fewest points. Sleep stages are left out because experts have not agreed on targets. The score needs 7 recorded nights in 14 for regularity; until then it is not shown.

## 3. Readiness (0 to 100, daily, optional)

On by default, and removable per tab or everywhere.

| Part | Points | Loses points when |
|---|---|---|
| Last night's sleep | 35 | The Sleep score is low |
| Resting heart rate | 30 | Above your usual |
| Overnight HRV | 20 | Below your usual |
| Recent activity load | 15 | The last 3 days are well above your last 4 weeks |

"Usual" is your typical value over the previous 28 days, with at least 14 recorded. Each part loses points in proportion to how unusual today is, not how high or low it is compared with other people.

- **Resting heart rate and HRV:** nothing is lost within half of your normal day-to-day scatter. All points are gone at 3.5 times that scatter.
- **Activity load:** active energy over the last 3 finished days against the 28 days before them. Nothing is lost up to 1.1 times usual, and all points are gone at 2 times.
- **Sleep:** the Sleep score, scaled to 35 points.
- **Missing parts:** sleep and resting heart rate are needed. If HRV or activity is missing, the rest are scaled up to 100 and the app says what is missing.

**Weak points:** this is the least proven of the three. A [review of training guided by HRV](https://pubmed.ncbi.nlm.nih.gov/34639599/) found small benefits that were mostly not statistically significant. The weights are my judgement. The wording must stay light ("Go easier if you can"), and it must never suggest that you are ill or safe to train. Workouts from Next Set count towards load only if Next Set saves them to Apple Health.

## 4. Trend engine

The engine describes change. It never says whether a change is healthy.

### How a comparison works

1. Take the period on screen and the same length of time before it.
2. Drop the highest and lowest fifth of each, then average the rest, so odd days cannot distort it.
3. Check the difference against that metric's **smallest meaningful change**.
4. Check it against normal day-to-day variation.
5. Label it.

| Label | Size needed (× smallest meaningful change) | Other rules |
|---|---|---|
| Early sign | 0.5 | Always says "may be noise" |
| Likely trend | 1 | 7 days or longer |
| Established trend | 1 | 30 days or longer, and both halves of the period moved the same way |

| Period | Recorded days needed in each period |
|---|---|
| 3 days | 3 |
| 7 days | 5 |
| 14 days | 9 |
| 30 days | 18 |
| 90 days | 54 |
| 1 year | 219 |

Below that, the app says how many more days it needs.

### Smallest meaningful change (starting values)

| Metric | Value | Basis |
|---|---|---|
| Sleep duration | 20 min | Judgement |
| Resting heart rate | 3 bpm | Watch error averages about 3.7 bpm per reading; averaging days reduces it |
| Overnight HRV | 15% | Watch error near 29% per reading |
| Weight | 0.5% | Normal swing within a week is about [0.35%](https://pubmed.ncbi.nlm.nih.gov/32353079/) |
| Steps | 1,000 a day | Judgement |
| VO2 max | 2 mL/kg/min | Judgement; single watch readings vary by more |

All other metrics also have a value, and every one of those is my judgement, because I found no published figure. Examples: blood pressure 5 mmHg, walking heart rate 4 bpm, bedtime 20 min, waist 2 cm, body fat 1 point, active energy 75 kcal, glucose 0.5 mmol/L. The full list is in `Catalogue.swift`. In the app you change how strict a metric is with its sensitivity setting. Metrics you make use 5% of their level.

### How often it is wrong

I ran invented sleep-like data through it thousands of times, with 45 minutes of normal nightly spread, 10% of nights missing and occasional odd nights. "False alarm" means a label appeared when nothing had changed. "Found" means a real 40-minute change got any label.

| Period | False early sign | False likely or established | Real 40 min change found |
|---|---|---|---|
| 3 days | 6.8% | 0% | 14% |
| 7 days | 5.3% | 1.0% | 19% |
| 14 days | 5.7% | 0.6% | 33% |
| 30 days | 5.1% | 0.8% | 64% |
| 90 days | 2.6% | 1.2% | 97% |
| 1 year | 3.6% | 0% | 100% |

On 14-day views, Relaxed cuts false alarms to about 2% but finds only 18% of real changes. Nitpicky finds 53%, with about 14% false alarms.

**What this means**

- With 50 metrics checked, expect two or three false early signs at any time on Standard. Today should therefore lead with likely and established trends, and show early signs below them.
- Short views genuinely cannot see moderate changes in noisy metrics. That is a limit of the data.
- My first version raised false early signs up to 21% of the time. I made it stricter for that reason.

### Other findings

"False alarm" is how often the rule spoke when nothing had changed, over 3,000 invented series on Standard. "Found" is how often it caught the real change described.

| View | Finding | Rule | False alarm | Found |
|---|---|---|---|---|
| Short | Sudden jump | Latest day 3.3 or more times the usual scatter from the previous 28 days | 0.6% (2.2% with odd nights included) | 52% of nights 150 min short |
| Short | Run | 6 or more recorded days in a row rising or falling, by at least the smallest meaningful change | 0.6% | Not measured |
| Short, medium | More variable | Day-to-day spread 2.1 times what it was over 14 days, 1.7 over 30, or 1.4 over 90 | 1.9% to 3.5% | 53% to 100% when spread about doubles |
| Short | Timing change | Bed and wake times go through the comparison above | As above | As above |
| Medium | When it shifted | The split date that best separates before from after, shown only with a likely or established change | Same as the change itself | Within 4 days in the test case |
| Long | Slow drift | A line that resists outliers (Theil-Sen) through weekly averages, with weeks consistently rising or falling | 0.7% | 64% of a 40 min drift over a year |
| Long | Same time last year | The last 30 or 90 days against the same days a year ago | About 5% early, under 1% stronger | 98% of a 40 min change |
| Long | Seasons | Two full years that rise and fall together | 0.1% | 54% of a 40 min swing |
| Long | Records | Highest and lowest week, after a year of history, ignoring readings you left out | A fact, so no label | |

My first proposal called the spread "more variable" at 1.5 times over 14 days. That needed to be higher, because 14 days is too few to judge spread well.

**Ranking:** stronger label first, then size relative to the smallest meaningful change, then most recent. One finding per metric is shown before a second appears.

**Links between metrics:** shown only with 60 or more shared days and a clear correlation after removing each metric's own trend. Unrelated metrics were linked in about 1 in 3,000 checks. Weak real links are usually missed. The wording is always "often move together", never "causes".

### Weak points

- Real readings are messier than my invented ones, so real false-alarm rates will differ.
- The smallest meaningful changes marked "judgement" have no published basis.
- Holidays, illness, a new watch or a software update can all look like a trend. The app can mark a new device, but cannot know the rest.

## 5. Urgent readings

The app uses fixed wording from the guideline sources, not its own judgement.

- Blood oxygen averaging under 90% for the day, or any temperature under 35.0 °C: repeat the reading. If it stays there, get urgent care. The day's average is used for oxygen because watches often misread it for a moment.
- Blood pressure over 180, or over 120 on the lower number: repeat it, then contact a doctor straight away, or call 000 with symptoms. The figures are from the American Heart Association. I did not find an Australian page with a figure for the public.
- Blood glucose under 4.0 mmol/L: follow your low glucose plan and measure again in 10 to 15 minutes ([NDSS](https://www.ndss.com.au/living-with-diabetes/management-and-care/hypoglycaemia/), February 2026).
- Resting heart rate over 100 on the last 3 recorded days: see a doctor.
- Chest pain, breathlessness or fainting with any reading: call 000.
- Any answer about self-harm on PHQ-9: Lifeline 13 11 14, or 000 if in danger.

The app may not see a reading until you open it, so it must never be presented as an alarm.

## 6. Workout effort

Heart rate during a workout is split into below moderate, moderate and above moderate. Moderate is 50 to 70% of a maximum estimated as 220 minus your age ([Better Health Channel](https://www.betterhealth.vic.gov.au/health/healthyliving/exercise-intensity), July 2024). That page gives no figure for vigorous, so the app does not name one. The maximum is a rough estimate and can be well off for one person. A gap of more than 2 minutes between readings is left out.

## 7. Next period estimate

Hidden with the Cycle category unless you turn it on. It repeats the middle length of your last 3 to 6 logged cycles and shows a range of days. It stays silent if your usual cycle is outside 21 to 35 days ([Healthdirect](https://www.healthdirect.gov.au/menstruation), October 2024) or your cycles differ by more than 9 days, which is my judgement. It never estimates fertile days.
