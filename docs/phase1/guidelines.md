# Guideline table

Compiled 2026-12-25. 57 entries, 11 with no guideline available. Generated from `guidelines.json`, which is the only place to edit a range.

**Checked** says how far I verified each entry:

- **Read:** I read the figure on the publisher's page or in the study.
- **Read, republished copy:** I read it on another organisation's page that repeats the original, because the original site refuses automated reading.
- **Not confirmed:** do not use until someone checks the original.

A blank **Slightly** or **Well outside** cell means the source gives no second limit. For those the app says "Outside guideline", because calling it slight or serious would be my invention.

## Sleep

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Sleep duration, 18 to 64 | 7 to 9 h | 6 to 7 h, or 9 to 10 h (proposed) | Under 6 h or over 10 h (proposed) | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Sleep duration, 65 and over | 7 to 8 h |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-older-adults/), March 2026 | Read, republished copy |
| Sleep regularity | "Consistent bed and wake up times" |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Sleep efficiency | 85% or more |  |  | [National Sleep Foundation (US) news release on its 2017 sleep quality report](https://www.eurekalert.org/news-releases/532436), January 2017 | Read |
| Time awake after falling asleep | 20 min or less |  |  | [National Sleep Foundation (US) news release](https://www.eurekalert.org/news-releases/532436), January 2017 | Read |
| Time to fall asleep | 30 min or less |  |  | [National Sleep Foundation (US) news release](https://www.eurekalert.org/news-releases/532436), January 2017 | Read |
| Sleep stages (REM, core, deep) | No guideline available |  |  | [National Sleep Foundation expert panel, Sleep Health 3(1)](https://pubmed.ncbi.nlm.nih.gov/28346153/), 2017 | Read |
| Sleeping wrist temperature | No guideline available |  |  |  |  |
| Breathing disturbances | Apple's own label: elevated or not elevated |  |  | [Apple HealthKit classification](https://developer.apple.com/documentation/healthkit/hkapplesleepingbreathingdisturbancesclassification), undated | Not confirmed |

- **Sleep duration, 18 to 64:** The 7 to 9 h range is confirmed and matches the Sleep Health Foundation. The 6 h and 10 h outer limits come from the National Sleep Foundation 2015 tables, which I could not open.
- **Sleep regularity:** No number is given, so the app describes regularity without a status.
- **Time to fall asleep:** A watch estimates this poorly.
- **Sleep stages (REM, core, deep):** The panel reported less or no agreement on stages, so no target is shown.
- **Sleeping wrist temperature:** Only meaningful as a change from usual.
- **Breathing disturbances:** Threshold not read yet. Show Apple's label and suggest a doctor if it is repeatedly elevated.

## Heart

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Resting heart rate, adults | 60 to 100 bpm | Under 60, or over 100 |  | [Healthdirect](https://www.healthdirect.gov.au/resting-heart-rate), May 2026 | Read |
| Overnight HRV (Apple Watch SDNN) | No guideline. Typical while asleep: 35 to 60 ms |  |  | [Apple Heart and Movement Study, npj Cardiovascular Health](https://pmc.ncbi.nlm.nih.gov/articles/PMC13463038/), 2026 | Read |
| All-day HRV (Apple Watch SDNN) | No guideline. Typical for age and sex, see hrv_reference |  |  | [Vively member data](https://www.vively.com.au/calculators/hrv-by-age), January 2024 to October 2026 | Read |
| Overnight HRV (RMSSD, iOS 27) | No guideline available |  |  |  |  |
| Heart rate recovery, 1 minute | More than 12 bpm | 12 bpm or less |  | [Cole 1999, New England Journal of Medicine](https://pubmed.ncbi.nlm.nih.gov/10536127/), 1999 | Read |
| Walking heart rate average | No guideline available |  |  |  |  |
| Atrial fibrillation burden, rhythm notices, ECG result | Show Apple's result only |  |  |  |  |
| Blood pressure, adults | Under 140 and under 90 mmHg |  | 140 or higher, or 90 or higher, when readings stay there | [Healthdirect](https://www.healthdirect.gov.au/high-blood-pressure-hypertension), November 2024 | Read |
| Very high blood pressure |  |  | Over 180, or over 120 on the lower number | [American Heart Association](https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings/when-to-call-911-for-high-blood-pressure), Undated page | Read |

- **Resting heart rate, adults:** The page says under 60 can be normal for young adults and physically fit people, so a low value alone gets a neutral note, not a warning.
- **Overnight HRV (Apple Watch SDNN):** Middle half of 83,492 Apple Watch users, median age 38, mostly men and mostly from the US. Not split by age. Shown as "typical, not a health target".
- **All-day HRV (Apple Watch SDNN):** 3,229 members of an Australian health company. Not peer reviewed, and members are not a cross-section of Australia. No figures for men under 30 or anyone 70 and over.
- **Overnight HRV (RMSSD, iOS 27):** A different measure. No Apple Watch reference found yet.
- **Heart rate recovery, 1 minute:** Measured after a maximal treadmill test in patients. A watch reading after an easy workout will look low, so show with that caution.
- **Walking heart rate average:** Depends on pace, hills and fitness.
- **Atrial fibrillation burden, rhythm notices, ECG result:** Never interpreted by the app. Any irregular rhythm notice links to advice to see a doctor.
- **Blood pressure, adults:** US sources use 130/80. The Australian figure is used. No agreed lower limit was found on the Healthdirect low blood pressure page.
- **Very high blood pressure:** Used only for the urgent message. I found no Healthdirect page with a number.

## Fitness

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Cardio fitness (VO2 max) | Typical middle half for age and sex, "typical, not a health target" |  |  | [Kaminsky 2015, FRIEND registry, Table 3](https://pmc.ncbi.nlm.nih.gov/articles/PMC4919021/), 2015 | Read |

- **Cardio fitness (VO2 max):** US data. Full table is in vo2max_reference below. A 2022 update exists but its tables were not available to me.

## Activity

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Steps | 7,000 or more a day |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps, companion statement](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Moderate to vigorous activity | 30 min or more on most days |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Muscle strengthening | 2 or more days a week |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Balance and mobility | 3 or more days a week |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Sitting and stand hours | "Limit" and "break up" long sitting |  |  | [Australian 24-hour movement guidelines (Department of Health), as republished by 10,000 Steps](https://www.10000steps.org.au/learn-and-discover/24-hr-movement-guidelines-adults/), March 2026 | Read, republished copy |
| Active energy, flights, distance, exercise ring | No guideline available |  |  |  |  |

- **Steps:** New in 2026. Written for people able to walk and who track steps.
- **Muscle strengthening:** Counted from strength workouts, including those Next Set writes to Apple Health.
- **Sitting and stand hours:** No number given. Apple's 12 stand hours is a goal, not a health guideline.
- **Active energy, flights, distance, exercise ring:** Personal goals only.

## Body

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Body mass index, adults | 18.5 to 24.9 | 25.0 to 29.9 | Under 18.5, or 30.0 and over | [Healthdirect](https://www.healthdirect.gov.au/body-mass-index-bmi-and-waist-circumference), December 2024 | Read |
| Waist, women | Under 80 cm | 80 to 87 cm (increased risk) | 88 cm or more (greatly increased) | [Healthdirect](https://www.healthdirect.gov.au/body-mass-index-bmi-and-waist-circumference), December 2024 | Read |
| Waist, men | Under 94 cm | 94 to 101 cm (increased risk) | 102 cm or more (greatly increased) | [Healthdirect](https://www.healthdirect.gov.au/body-mass-index-bmi-and-waist-circumference), December 2024 | Read |
| Weight | Shown through BMI and waist only |  |  |  |  |
| Body fat, lean mass | No guideline available |  |  |  |  |

- **Body mass index, adults:** Better Health Channel notes different risk at the same BMI for some populations, including people of Asian descent and Torres Strait Islander and Maori people. Less useful for muscular people and not for pregnancy.
- **Weight:** A weight alone has no guideline.
- **Body fat, lean mass:** I found no agreed Australian range. Home scales also vary a lot.

## Vitals

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Respiratory rate at rest, adults | 12 to 18 a minute | 18 to 25 a minute | Under 12 or over 25 a minute | [Cleveland Clinic](https://my.clevelandclinic.org/health/articles/10881-vital-signs), March 2023 | Read |
| Blood oxygen | 95% or more | 90 to 94%: repeat the reading, seek medical advice if it stays low | Under 90%: seek urgent care | [WHO pulse oximetry training manual, as reproduced by PhenX Toolkit](https://www.phenxtoolkit.org/protocols/view/91102), Undated copy | Read, republished copy |
| Body temperature | Below 38.0 °C |  | 38.0 °C or higher (fever), or under 35.0 °C (hypothermia) | [Healthdirect](https://www.healthdirect.gov.au/fever), Fever: November 2026. Hypothermia: May 2026 | Read |
| Blood glucose, no diabetes | 4.0 to 7.8 mmol/L |  |  | [Diabetes Australia](https://www.diabetesaustralia.com.au/managing-diabetes/blood-glucose-range/), Page undated | Read |

- **Respiratory rate at rest, adults:** No Australian public page found. Sleeping rates can be lower than waking ones.
- **Blood oxygen:** Watch readings can be out by about 4 points either way. Different targets apply to some lung conditions.
- **Body temperature:** Average mouth temperature is about 36.5 °C.
- **Blood glucose, no diabetes:** If you have diabetes, your care team sets the target, so the app shows no status.

## Lab

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Cholesterol and triglycerides | No guideline available |  |  | [Healthdirect](https://www.healthdirect.gov.au/cholesterol-and-lipid-tests), March 2025 | Read |
| Low blood glucose |  |  | Under 4.0 mmol/L | [NDSS (National Diabetes Services Scheme)](https://www.ndss.com.au/living-with-diabetes/management-and-care/hypoglycaemia/), February 2026 | Read |

- **Cholesterol and triglycerides:** Healthdirect says to ask your doctor for your target because it depends on overall heart risk. Show the lab's own range if you enter one.
- **Low blood glucose:** Version 6.0.0 of the fact sheet, which calls a level below 4.0 mmol/L a hypo and says to recheck after 10 to 15 minutes. Used only for the message that asks you to check a low reading.

## Nutrition

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Sodium | 2,000 mg a day or less (5 g salt) |  |  | [Heart Foundation; same figure from WHO](https://www.heartfoundation.org.au/healthy-living/healthy-eating/salt-and-heart-health), WHO: January 2026 | Read |
| Fibre, men | 30 g a day |  |  | [Better Health Channel (Victorian Government)](https://www.betterhealth.vic.gov.au/health/healthyliving/fibre-in-food), December 2025 | Read |
| Fibre, women | 25 g a day |  |  | [Better Health Channel (Victorian Government)](https://www.betterhealth.vic.gov.au/health/healthyliving/fibre-in-food), December 2025 | Read |
| Fluids | About 2.6 L a day (men), 2 L (women) |  |  | [Better Health Channel (Victorian Government)](https://www.betterhealth.vic.gov.au/health/healthyliving/water-a-vital-nutrient), January 2026 | Read |
| Free sugars | Under 10% of energy |  |  | [World Health Organization](https://www.who.int/news-room/fact-sheets/detail/healthy-diet), January 2026 | Read |
| Saturated fat | 10% of energy or less |  |  | [World Health Organization](https://www.who.int/news-room/fact-sheets/detail/healthy-diet), January 2026 | Read |
| Potassium | 3,510 mg a day or more |  |  | [World Health Organization](https://www.who.int/news-room/fact-sheets/detail/healthy-diet), January 2026 | Read |
| Protein | 10 to 15% of energy |  |  | [World Health Organization](https://www.who.int/news-room/fact-sheets/detail/healthy-diet), January 2026 | Read |
| Caffeine, healthy adults | About 400 mg a day or less |  | Over 600 mg a day | [Healthdirect](https://www.healthdirect.gov.au/caffeine), August 2025 | Read |
| Vitamins, minerals and other nutrients | To be added |  |  | [Nutrient Reference Values for Australia and New Zealand](https://www.eatforhealth.gov.au/nutrient-reference-values), 2006, part updated 2017 | Not confirmed |

- **Fibre, women:** 28 g in pregnancy (19 and over).
- **Fluids:** A guide that rises with heat and exercise, so under-target days are not flagged.
- **Free sugars:** Apple Health stores total sugar, not free sugar, so no status can be given.
- **Protein:** A general population figure. Many people who lift aim higher, so treat as information, not a limit.
- **Caffeine, healthy adults:** Lower limits apply in pregnancy.
- **Vitamins, minerals and other nutrients:** The site refuses automated reading. I need the PDF from you, or these stay without a status.

## Alcohol

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Alcohol, healthy adults | 10 standard drinks a week or less, and 4 or less on any day |  |  | [NHMRC guidelines, as stated by the Alcohol and Drug Foundation](https://adf.org.au/reducing-risk/alcohol/alcohol-guidelines/), December 2020 | Read, republished copy |

- **Alcohol, healthy adults:** None is safest in pregnancy, when breastfeeding and under 18.

## Hearing

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Sound exposure | 80 dB for up to 40 h a week, or 90 dB for up to 4 h a week |  |  | [World Health Organization](https://www.who.int/news-room/questions-and-answers/item/deafness-and-hearing-loss-safe-listening), March 2026 | Read |

- **Sound exposure:** A weekly dose, not a single level: every 3 dB up halves the time.

## Mobility

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Walking speed | Published average for age and sex, "typical, not a health target" |  |  | [Bohannon and Andrews 2011](https://pubmed.ncbi.nlm.nih.gov/21820535/), 2011 | Read |
| Walking steadiness | Apple's own label: OK, Low, Very Low |  |  | [Apple HealthKit](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applewalkingsteadiness), undated | Not confirmed |
| Step length, asymmetry, double support, stair speed, six-minute walk | No guideline available |  |  |  |  |

- **Walking speed:** Walked on a measured course. An iPhone measures ordinary walking, which is usually slower.
- **Step length, asymmetry, double support, stair speed, six-minute walk:** No agreed public range for phone measurements found.

## Wellbeing

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| PHQ-9 depression questionnaire | 0 to 4 | 5 to 9 mild, 10 to 14 moderate | 15 to 19 moderately severe, 20 or more severe | [Kroenke 2001, J Gen Intern Med](https://pubmed.ncbi.nlm.nih.gov/11556941/), 2001 | Read |
| GAD-7 anxiety questionnaire | 0 to 4 | 5 to 9 mild, 10 to 14 moderate | 15 or more severe | [Spitzer 2006, Arch Intern Med](https://pubmed.ncbi.nlm.nih.gov/16717171/), 2006 | Read |
| State of mind, mindful minutes, time in daylight | No guideline available |  |  |  |  |

- **PHQ-9 depression questionnaire:** Shown as the published bands, never as a diagnosis. 10 or more suggests talking to a GP. Any thoughts of self-harm: Lifeline 13 11 14, or 000 in danger.
- **GAD-7 anxiety questionnaire:** Band numbers came from search results that quote the paper, as its abstract does not list them.

## Outdoors

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| UV index | 0 to 2: no sun protection needed for most people |  | 3 or above: sun protection | [Cancer Council Australia](https://www.cancer.org.au/cancer-information/causes-and-prevention/sun-safety/uv-index), Page undated | Read |

## Cycle

| Metric | Within guideline | Slightly outside | Well outside | Source and date | Checked |
|---|---|---|---|---|---|
| Cycle length | 21 to 35 days |  | Under 21 days, or more than 2 months: see a doctor | [Healthdirect](https://www.healthdirect.gov.au/menstruation), October 2024 | Read |
| Period length | 3 to 7 days |  | More than 8 days: see a doctor | [Healthdirect](https://www.healthdirect.gov.au/menstruation), October 2024 | Read |

- **Cycle length:** Hidden unless you turn cycle tracking on.
- **Period length:** Hidden unless you turn cycle tracking on.

## Cardio fitness reference (mL/kg/min)

FRIEND registry, 2015, treadmill tests. Typical values, not health targets. Percentiles by age.

| Sex | Age | 5th | 10th | 25th | 50th | 75th | 90th | 95th |
|---|---|---|---|---|---|---|---|---|
| Men | 20-29 | 29.0 | 32.1 | 40.1 | 48.0 | 55.2 | 61.8 | 66.3 |
| Men | 30-39 | 27.2 | 30.2 | 35.9 | 42.4 | 49.2 | 56.5 | 59.8 |
| Men | 40-49 | 24.2 | 26.8 | 31.9 | 37.8 | 45.0 | 52.1 | 55.6 |
| Men | 50-59 | 20.9 | 22.8 | 27.1 | 32.6 | 39.7 | 45.6 | 50.7 |
| Men | 60-69 | 17.4 | 19.8 | 23.7 | 28.2 | 34.5 | 40.3 | 43.0 |
| Men | 70-79 | 16.3 | 17.1 | 20.4 | 24.4 | 30.4 | 36.6 | 39.7 |
| Women | 20-29 | 21.7 | 23.9 | 30.5 | 37.6 | 44.7 | 51.3 | 56.0 |
| Women | 30-39 | 19.0 | 20.9 | 25.3 | 30.2 | 36.1 | 41.4 | 45.8 |
| Women | 40-49 | 17.0 | 18.8 | 22.1 | 26.7 | 32.4 | 38.4 | 41.7 |
| Women | 50-59 | 16.0 | 17.3 | 19.9 | 23.4 | 27.6 | 32.0 | 35.9 |
| Women | 60-69 | 13.4 | 14.6 | 17.2 | 20.0 | 23.8 | 27.0 | 29.4 |
| Women | 70-79 | 13.1 | 13.6 | 15.6 | 18.3 | 20.8 | 23.1 | 24.1 |

## HRV reference (ms, Apple Watch SDNN, all day)

Vively members with an Apple Watch, 2024 to 2026. All-day SDNN. Typical values, not health targets. Percentiles by age.

| Sex | Age | 10th | 25th | 50th | 75th | 90th |
|---|---|---|---|---|---|---|
| Men | 30-39 | 31 | 39 | 48 | 58 | 71 |
| Men | 40-49 | 28 | 33 | 40 | 49 | 57 |
| Men | 50-59 | 23 | 29 | 35 | 43 | 51 |
| Men | 60-69 | 23 | 27 | 32 | 44 | 65 |
| Women | 18-29 | 33 | 39 | 48 | 57 | 73 |
| Women | 30-39 | 30 | 36 | 42 | 53 | 64 |
| Women | 40-49 | 27 | 31 | 37 | 43 | 51 |
| Women | 50-59 | 24 | 28 | 34 | 40 | 46 |
| Women | 60-69 | 22 | 25 | 29 | 36 | 45 |

## Resting heart rate reference (bpm, all wearables)

Vively members, all wearables, 2024 to 2026. Used in Health Age only; the health range is Healthdirect's 60 to 100. Typical values, not health targets. Percentiles by age.

| Sex | Age | 10th | 25th | 50th | 75th | 90th |
|---|---|---|---|---|---|---|
| Men | 18-29 | 43 | 49 | 56 | 64 | 71 |
| Men | 30-39 | 47 | 52 | 57 | 63 | 70 |
| Men | 40-49 | 49 | 54 | 59 | 65 | 71 |
| Men | 50-59 | 49 | 54 | 60 | 66 | 71 |
| Men | 60-69 | 48 | 53 | 57 | 64 | 70 |
| Women | 18-29 | 54 | 58 | 64 | 69 | 73 |
| Women | 30-39 | 52 | 58 | 63 | 69 | 74 |
| Women | 40-49 | 53 | 58 | 64 | 69 | 74 |
| Women | 50-59 | 53 | 58 | 63 | 68 | 73 |
| Women | 60-69 | 53 | 58 | 63 | 68 | 72 |

## Walking speed reference (m/s)

| Age | Men | Women |
|---|---|---|
| 20-29 | 1.36 | 1.34 |
| 30-39 | 1.43 | 1.34 |
| 40-49 | 1.43 | 1.39 |
| 50-59 | 1.43 | 1.31 |
| 60-69 | 1.34 | 1.24 |
| 70-79 | 1.26 | 1.13 |
| 80-99 | 0.97 | 0.94 |
