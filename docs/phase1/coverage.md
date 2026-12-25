# Apple Health coverage

Checked against Apple's developer documentation and the iOS 27 iPhone User Guide on 25 December 2026.

| Mark | Meaning | Count |
|---|---|---|
| **Full** | Everything Apple Health shows is available to this app | 17 |
| **Partial** | Available with a limit Apple sets | 13 |
| **Rebuilt by us** | Apple keeps its version private, so we make our own | 8 |
| **Not possible** | Apple gives other apps no access, or it cannot be confirmed | 7 |

## What the first version leaves out

The tables below say what Apple allows. These parts are allowed but **not built yet**:

| Feature | What the app does now |
|---|---|
| Workout routes on a map | Shows the workout without a map |
| Apple's own ring goals and ring history | Shows move, exercise and stand figures with goals you set here |
| Adding state of mind, questionnaires, cycle events, heart notices or medicines | Shows what Apple Health holds. Add them in Apple Health |
| Symptom severity | Counts each time a symptom was logged. One you add is kept in this app only |
| Menopause types, and the second HRV type (RMSSD) | Not read |
| Blood type, skin type and wheelchair setting | Not read. Date of birth and sex are read, to pick the right published range |
| ECG trace | Shows Apple's result and average heart rate, not the line |

With an export file, the app reads numbers, sleep, symptoms and workouts. It does not read ECGs, hearing tests, medicines or notices from the file.

## Know this early

1. **All of it depends on the Phase 0 test.** If SideStore signing drops health access, every "Full" below becomes unavailable.
2. **The app cannot tell when you refuse a permission.** Apple hides that on purpose. Missing data and refused data look the same, so the app will say "No data, or not shared" and never show zero.
3. **Medical ID, Health Sharing and the medical notices stay in Apple Health.** Keep Apple Health installed and set up.
4. **Your iPhone model and iOS version matter.** Medications need iOS 26, and some newer types need iOS 27.

## Activity and workouts

| Feature | Coverage | Why |
|---|---|---|
| Steps, distance, flights, energy, wheelchair pushes | **Full** | Read and add. Every type below is open to other apps. |
| Activity rings (Move, Exercise, Stand) | **Partial** | Read only. Goals can be shown but not changed; Apple does not let apps save ring summaries. |
| Workouts, effort scores, running, cycling and swimming detail | **Full** | Read, including what Next Set saves. Workout routes are readable too. |
| Heart rate zones | **Rebuilt by us** | The app splits a workout into below, within and above moderate effort, from published figures. See methods.md. |
| Cardio fitness (VO2 max) and low cardio fitness notices | **Full** | Read. The notices are read only. |

## Heart

| Feature | Coverage | Why |
|---|---|---|
| Heart rate, resting, walking, recovery, HRV (SDNN) | **Full** | Read. Walking average cannot be added by hand. A second HRV type, RMSSD, exists from iOS 27. |
| ECG recordings | **Partial** | Read only. Past recordings can be shown; a new one can only be taken in Apple's ECG app. |
| High, low and irregular rhythm notices, AFib burden, hypertension notices | **Partial** | Read only, after Apple has issued them. We cannot create or replace these medical features. Hypertension notices need iOS 26.2. |
| Blood pressure | **Full** | Read and add. |

## Sleep and overnight

| Feature | Coverage | Why |
|---|---|---|
| Sleep duration, stages, bed and wake times | **Full** | Read and add. |
| Sleeping wrist temperature | **Partial** | Read only. |
| Breathing disturbances | **Partial** | Read, iOS 18 or later. Apple's sleep apnoea notification itself cannot be reproduced. |
| Sleep Score | **Rebuilt by us** | No Apple type exists for it in the documentation I read. |
| Overnight summary (Vitals) | **Rebuilt by us** | Built from heart rate, breathing, temperature, oxygen and sleep. |
| Sleep schedules, alarms and Sleep Focus | **Not possible** | No access for other apps. We can link to Apple's settings. |

## Body, vitals and lab

| Feature | Coverage | Why |
|---|---|---|
| Weight, height, BMI, body fat, lean mass, waist | **Full** | Read and add. Hip measurement needs iOS 27.3. |
| Breathing rate, oxygen, body temperature, glucose, insulin, lung function, inhaler use, falls | **Full** | Read and add. |
| Lab results from a hospital or clinic (Health Records) | **Not possible** | Needs a separate Apple capability and a supported provider. I could not confirm a free account can use it, so plan without it. You can type results in. |
| Lab results you enter | **Rebuilt by us** | Our own store, with the lab's own range beside each value. |

## Nutrition

| Feature | Coverage | Why |
|---|---|---|
| Energy, protein, fibre, water, caffeine, vitamins, minerals and alcohol | **Full** | Read and add. 39 nutrient types. |
| Food database and barcode scanning | **Not possible** | Not part of Apple Health, and most databases need an online account. |

## Mobility

| Feature | Coverage | Why |
|---|---|---|
| Walking speed, step length, asymmetry, stairs, six-minute walk | **Full** | Read. |
| Walking steadiness and its notices | **Partial** | Read only. |

## Hearing

| Feature | Coverage | Why |
|---|---|---|
| Headphone and environmental sound levels | **Full** | Read. Loud environment notices are read only. |
| Hearing test results (audiograms) | **Partial** | Results can be read. The AirPods hearing test and hearing aid features stay with Apple. |

## Mental wellbeing and symptoms

| Feature | Coverage | Why |
|---|---|---|
| State of mind, PHQ-9, GAD-7, mindful minutes, daylight | **Full** | Types are open from iOS 18 and Apple lists no read-only limit. Saving still needs a test on your phone. |
| Symptoms | **Full** | All 39 symptom types can be read and added. |

## Medications

| Feature | Coverage | Why |
|---|---|---|
| Medication list and logged doses | **Partial** | Readable from iOS 26 only, and you choose each medication to share. On iOS 18 nothing is readable. |
| Interaction checks, pill camera and medication education | **Not possible** | No access. The app must never advise on medication changes anyway. |

## Cycle tracking (hidden unless turned on)

| Feature | Coverage | Why |
|---|---|---|
| Periods, ovulation, pregnancy, menopause and related logs | **Full** | Read and add. Menopause types need iOS 27. |
| Irregular cycle notices | **Partial** | Read only. |
| Period and fertile window predictions | **Rebuilt by us** | Apple's predictions are not shared. A simple estimate is possible, clearly labelled and never as contraception. |

## Whole-app features

| Feature | Coverage | Why |
|---|---|---|
| Health Age | **Rebuilt by us** | No Apple type for the result. Method proposed in methods.md. Never presented as Apple's. |
| Trends, highlights and insights | **Rebuilt by us** | Our trend engine, over every timeframe. |
| Favourites and Summary | **Rebuilt by us** | Our tabs, with free ordering, pinning and naming. Your Apple favourites cannot be read, so you pick again once. |
| Sources | **Partial** | We show which app or device made each reading and let you exclude it here. Changing Apple's source order or permissions happens in Apple Health. |
| Manual entry | **Full** | For every type that is not marked read only. |
| Editing and deleting | **Partial** | Apple only lets an app delete what it saved itself. Everything else is corrected inside this app only, reversibly. |
| Reminders | **Full** | Local notifications for logging and routines. |
| Alerts when a reading looks unusual | **Partial** | Checked reliably when you open the app. Checking in the background needs another Apple permission that may not survive SideStore signing. Never rely on this app for urgent alerts. |
| Export and backup | **Full** | Files you save yourself. No cloud account. |
| Health details: date of birth, sex, blood type, skin type, wheelchair use | **Partial** | Read only. Change them in Apple Health. |
| Medical ID and emergency access | **Not possible** | No access for other apps. Keep it filled in within Apple Health, because first responders use that one. |
| Health Sharing with family | **Not possible** | No access, and it would go against keeping data on your phone. |
| Organ donor registration | **Not possible** | Apple's own service, with nothing for other apps to connect to. |

## Every data type

Read from Apple's documentation feed. **Read only** means Apple's page says apps cannot save it. **No limit stated** means the page does not say so; reading and adding should both work, but need confirming on a phone.

| Group | Type | First iOS | Access |
|---|---|---|---|
| Activity | `stepcount` | 8.0 | No limit stated |
| Activity | `distancewalkingrunning` | 8.0 | No limit stated |
| Activity | `runninggroundcontacttime` | 16.0 | No limit stated |
| Activity | `runningpower` | 16.0 | No limit stated |
| Activity | `runningspeed` | 16.0 | No limit stated |
| Activity | `runningstridelength` | 16.0 | No limit stated |
| Activity | `runningverticaloscillation` | 16.0 | No limit stated |
| Activity | `distancecycling` | 8.0 | No limit stated |
| Activity | `pushcount` | 10.0 | No limit stated |
| Activity | `distancewheelchair` | 10.0 | No limit stated |
| Activity | `swimmingstrokecount` | 10.0 | No limit stated |
| Activity | `distanceswimming` | 10.0 | No limit stated |
| Activity | `distancedownhillsnowsports` | 11.2 | No limit stated |
| Activity | `basalenergyburned` | 8.0 | No limit stated |
| Activity | `activeenergyburned` | 8.0 | No limit stated |
| Activity | `flightsclimbed` | 8.0 | No limit stated |
| Activity | `nikefuel` | 8.0 | No limit stated |
| Activity | `appleexercisetime` | 9.3 | No limit stated |
| Activity | `applemovetime` | 14.5 | No limit stated |
| Activity | `applestandtime` | 13.0 | No limit stated |
| Activity | `vo2max` | 11.0 | No limit stated |
| Activity | `crosscountryskiingspeed` | 18.0 | No limit stated |
| Activity | `cyclingcadence` | 17.0 | No limit stated |
| Activity | `cyclingfunctionalthresholdpower` | 17.0 | No limit stated |
| Activity | `cyclingpower` | 17.0 | No limit stated |
| Activity | `cyclingspeed` | 17.0 | No limit stated |
| Activity | `distancecrosscountryskiing` | 18.0 | No limit stated |
| Activity | `distancepaddlesports` | 18.0 | No limit stated |
| Activity | `distancerowing` | 18.0 | No limit stated |
| Activity | `distanceskatingsports` | 18.0 | No limit stated |
| Activity | `estimatedworkouteffortscore` | 18.0 | No limit stated |
| Activity | `paddlesportsspeed` | 18.0 | No limit stated |
| Activity | `physicaleffort` | 17.0 | No limit stated |
| Activity | `rowingspeed` | 18.0 | No limit stated |
| Activity | `workouteffortscore` | 18.0 | No limit stated |
| Body measurements | `height` | 8.0 | No limit stated |
| Body measurements | `bodymass` | 8.0 | No limit stated |
| Body measurements | `bodymassindex` | 8.0 | No limit stated |
| Body measurements | `leanbodymass` | 8.0 | No limit stated |
| Body measurements | `bodyfatpercentage` | 8.0 | No limit stated |
| Body measurements | `waistcircumference` | 11.0 | No limit stated |
| Body measurements | `applesleepingwristtemperature` | 16.0 | Read only |
| Reproductive health | `basalbodytemperature` | 9.0 | No limit stated |
| Hearing | `environmentalaudioexposure` | 13.0 | No limit stated |
| Hearing | `environmentalsoundreduction` | 16.0 | No limit stated |
| Hearing | `headphoneaudioexposure` | 13.0 | No limit stated |
| Vital signs | `heartrate` | 8.0 | No limit stated |
| Vital signs | `restingheartrate` | 11.0 | No limit stated |
| Vital signs | `walkingheartrateaverage` | 11.0 | Read only |
| Vital signs | `heartratevariabilitysdnn` | 11.0 | No limit stated |
| Vital signs | `heartraterecoveryoneminute` | 16.0 | No limit stated |
| Vital signs | `atrialfibrillationburden` | 16.0 | Read only |
| Vital signs | `oxygensaturation` | 8.0 | No limit stated |
| Vital signs | `bodytemperature` | 8.0 | No limit stated |
| Vital signs | `bloodpressurediastolic` | 8.0 | No limit stated |
| Vital signs | `bloodpressuresystolic` | 8.0 | No limit stated |
| Vital signs | `respiratoryrate` | 8.0 | No limit stated |
| Lab and test results | `bloodglucose` | 8.0 | No limit stated |
| Lab and test results | `electrodermalactivity` | 8.0 | No limit stated |
| Lab and test results | `forcedexpiratoryvolume1` | 8.0 | No limit stated |
| Lab and test results | `forcedvitalcapacity` | 8.0 | No limit stated |
| Lab and test results | `inhalerusage` | 8.0 | No limit stated |
| Lab and test results | `insulindelivery` | 11.0 | No limit stated |
| Lab and test results | `numberoftimesfallen` | 8.0 | No limit stated |
| Lab and test results | `peakexpiratoryflowrate` | 8.0 | No limit stated |
| Lab and test results | `peripheralperfusionindex` | 8.0 | No limit stated |
| Mindfulness and Sleep | `applesleepingbreathingdisturbances` | 18.0 | No limit stated |
| Nutrition | `dietarybiotin` | 8.0 | No limit stated |
| Nutrition | `dietarycaffeine` | 8.0 | No limit stated |
| Nutrition | `dietarycalcium` | 8.0 | No limit stated |
| Nutrition | `dietarycarbohydrates` | 8.0 | No limit stated |
| Nutrition | `dietarychloride` | 8.0 | No limit stated |
| Nutrition | `dietarycholesterol` | 8.0 | No limit stated |
| Nutrition | `dietarychromium` | 8.0 | No limit stated |
| Nutrition | `dietarycopper` | 8.0 | No limit stated |
| Nutrition | `dietaryenergyconsumed` | 8.0 | No limit stated |
| Nutrition | `dietaryfatmonounsaturated` | 8.0 | No limit stated |
| Nutrition | `dietaryfatpolyunsaturated` | 8.0 | No limit stated |
| Nutrition | `dietaryfatsaturated` | 8.0 | No limit stated |
| Nutrition | `dietaryfattotal` | 8.0 | No limit stated |
| Nutrition | `dietaryfiber` | 8.0 | No limit stated |
| Nutrition | `dietaryfolate` | 8.0 | No limit stated |
| Nutrition | `dietaryiodine` | 8.0 | No limit stated |
| Nutrition | `dietaryiron` | 8.0 | No limit stated |
| Nutrition | `dietarymagnesium` | 8.0 | No limit stated |
| Nutrition | `dietarymanganese` | 8.0 | No limit stated |
| Nutrition | `dietarymolybdenum` | 8.0 | No limit stated |
| Nutrition | `dietaryniacin` | 8.0 | No limit stated |
| Nutrition | `dietarypantothenicacid` | 8.0 | No limit stated |
| Nutrition | `dietaryphosphorus` | 8.0 | No limit stated |
| Nutrition | `dietarypotassium` | 8.0 | No limit stated |
| Nutrition | `dietaryprotein` | 8.0 | No limit stated |
| Nutrition | `dietaryriboflavin` | 8.0 | No limit stated |
| Nutrition | `dietaryselenium` | 8.0 | No limit stated |
| Nutrition | `dietarysodium` | 8.0 | No limit stated |
| Nutrition | `dietarysugar` | 8.0 | No limit stated |
| Nutrition | `dietarythiamin` | 8.0 | No limit stated |
| Nutrition | `dietaryvitamina` | 8.0 | No limit stated |
| Nutrition | `dietaryvitaminb12` | 8.0 | No limit stated |
| Nutrition | `dietaryvitaminb6` | 8.0 | No limit stated |
| Nutrition | `dietaryvitaminc` | 8.0 | No limit stated |
| Nutrition | `dietaryvitamind` | 8.0 | No limit stated |
| Nutrition | `dietaryvitamine` | 8.0 | No limit stated |
| Nutrition | `dietaryvitamink` | 8.0 | No limit stated |
| Nutrition | `dietarywater` | 9.0 | No limit stated |
| Nutrition | `dietaryzinc` | 8.0 | No limit stated |
| Alcohol consumption | `bloodalcoholcontent` | 8.0 | No limit stated |
| Alcohol consumption | `numberofalcoholicbeverages` | 15.0 | No limit stated |
| Mobility | `applewalkingsteadiness` | 15.0 | Read only |
| Mobility | `sixminutewalktestdistance` | 14.0 | No limit stated |
| Mobility | `walkingspeed` | 14.0 | No limit stated |
| Mobility | `walkingsteplength` | 14.0 | No limit stated |
| Mobility | `walkingasymmetrypercentage` | 14.0 | No limit stated |
| Mobility | `walkingdoublesupportpercentage` | 14.0 | No limit stated |
| Mobility | `stairascentspeed` | 14.0 | No limit stated |
| Mobility | `stairdescentspeed` | 14.0 | No limit stated |
| UV exposure | `timeindaylight` | 17.0 | No limit stated |
| UV exposure | `uvexposure` | 9.0 | No limit stated |
| Diving | `underwaterdepth` | 16.0 | No limit stated |
| Diving | `watertemperature` | 16.0 | No limit stated |
| Newer types | `heartratevariabilityrmssd` | 27.0 | No limit stated |
| Newer types | `hipcircumference` | 27.3 | No limit stated |
| Activity | `applestandhour` | 9.0 | No limit stated |
| Activity | `lowcardiofitnessevent` | 14.3 | Read only |
| Reproductive Health | `menstrualflow` | 9.0 | No limit stated |
| Reproductive Health | `intermenstrualbleeding` | 9.0 | No limit stated |
| Reproductive Health | `infrequentmenstrualcycles` | 16.0 | Read only |
| Reproductive Health | `irregularmenstrualcycles` | 16.0 | Read only |
| Reproductive Health | `persistentintermenstrualbleeding` | 16.0 | Read only |
| Reproductive Health | `prolongedmenstrualperiods` | 16.0 | Read only |
| Reproductive Health | `cervicalmucusquality` | 9.0 | No limit stated |
| Reproductive Health | `ovulationtestresult` | 9.0 | No limit stated |
| Reproductive Health | `progesteronetestresult` | 15.0 | No limit stated |
| Reproductive Health | `sexualactivity` | 9.0 | No limit stated |
| Reproductive Health | `contraceptive` | 14.3 | No limit stated |
| Reproductive Health | `pregnancy` | 14.3 | No limit stated |
| Reproductive Health | `pregnancytestresult` | 15.0 | No limit stated |
| Reproductive Health | `lactation` | 14.3 | No limit stated |
| Reproductive Health | `menopausalstate` | 27.0 | No limit stated |
| Reproductive Health | `bleedingaftermenopause` | 27.0 | No limit stated |
| Hearing | `environmentalaudioexposureevent` | 14.0 | Read only |
| Hearing | `headphoneaudioexposureevent` | 14.2 | No limit stated |
| Hearing | `audioexposureevent` | 13.0 | Replaced, not used |
| Vital Signs | `lowheartrateevent` | 12.2 | Read only |
| Vital Signs | `highheartrateevent` | 12.2 | Read only |
| Vital Signs | `irregularheartrhythmevent` | 12.2 | Read only |
| Mobility | `applewalkingsteadinessevent` | 15.0 | Read only |
| Mindfulness and Sleep | `mindfulsession` | 10.0 | No limit stated |
| Mindfulness and Sleep | `sleepanalysis` | 8.0 | No limit stated |
| Self Care | `toothbrushingevent` | 13.0 | No limit stated |
| Self Care | `handwashingevent` | 14.0 | No limit stated |
| Newer types | `hypertensionevent` | 26.2 | No limit stated |
| Symptom | `abdominalcramps` | 13.6 | No limit stated |
| Symptom | `bloating` | 13.6 | No limit stated |
| Symptom | `constipation` | 13.6 | No limit stated |
| Symptom | `diarrhea` | 13.6 | No limit stated |
| Symptom | `heartburn` | 13.6 | No limit stated |
| Symptom | `nausea` | 13.6 | No limit stated |
| Symptom | `vomiting` | 13.6 | No limit stated |
| Symptom | `appetitechanges` | 13.6 | No limit stated |
| Symptom | `chills` | 13.6 | No limit stated |
| Symptom | `dizziness` | 13.6 | No limit stated |
| Symptom | `fainting` | 13.6 | No limit stated |
| Symptom | `fatigue` | 13.6 | No limit stated |
| Symptom | `fever` | 13.6 | No limit stated |
| Symptom | `generalizedbodyache` | 13.6 | No limit stated |
| Symptom | `hotflashes` | 13.6 | No limit stated |
| Symptom | `chesttightnessorpain` | 13.6 | No limit stated |
| Symptom | `coughing` | 13.6 | No limit stated |
| Symptom | `rapidpoundingorflutteringheartbeat` | 13.6 | No limit stated |
| Symptom | `shortnessofbreath` | 13.6 | No limit stated |
| Symptom | `skippedheartbeat` | 13.6 | No limit stated |
| Symptom | `wheezing` | 13.6 | No limit stated |
| Symptom | `lowerbackpain` | 13.6 | No limit stated |
| Symptom | `headache` | 13.6 | No limit stated |
| Symptom | `memorylapse` | 14.0 | No limit stated |
| Symptom | `moodchanges` | 13.6 | No limit stated |
| Symptom | `lossofsmell` | 13.6 | No limit stated |
| Symptom | `lossoftaste` | 13.6 | No limit stated |
| Symptom | `runnynose` | 13.6 | No limit stated |
| Symptom | `sorethroat` | 13.6 | No limit stated |
| Symptom | `sinuscongestion` | 13.6 | No limit stated |
| Symptom | `breastpain` | 13.6 | No limit stated |
| Symptom | `pelvicpain` | 13.6 | No limit stated |
| Symptom | `vaginaldryness` | 14.0 | No limit stated |
| Symptom | `acne` | 13.6 | No limit stated |
| Symptom | `dryskin` | 14.0 | No limit stated |
| Symptom | `hairloss` | 14.0 | No limit stated |
| Symptom | `nightsweats` | 14.0 | No limit stated |
| Symptom | `sleepchanges` | 13.6 | No limit stated |
| Symptom | `bladderincontinence` | 14.0 | No limit stated |
| Nutrition | `food` | 8.0 | No limit stated |
| Other | `hkworkouttype` | 8.0 | No limit stated |
| Other | `hkworkoutroutetypeidentifier` | 11.0 | No limit stated |
| Other | `hkelectrocardiogramtype` | 14.0 | Read only |
| Other | `hkaudiogramsampletype` | 13.0 | No limit stated |
| Other | `hkstateofmindtype` | 18.0 | No limit stated |
| Other | `hkscoredassessmenttype` | 18.0 | No limit stated |
| Other | `hkvisionprescriptiontype` | 16.0 | No limit stated |
| Other | `hkmedicationdoseeventtype` | 26.0 | Per item, iOS 26 |
| Other | `hkuserannotatedmedicationtype` | 26.0 | Per item, iOS 26 |
| Other | `hkactivitysummarytype` | 9.3 | Read only |
| Other | `hkheartbeatseriessample` | 13.0 | No limit stated |
| Other | `hkclinicaltype` | 12.0 | Read only |

204 types listed.

## Sources

- [HealthKit data types](https://developer.apple.com/documentation/healthkit/data-types), [quantity types](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier), [category types](https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier)
- [Authorising access](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data), [HealthKit updates](https://developer.apple.com/documentation/updates/healthkit), [clinical records](https://developer.apple.com/documentation/healthkit/accessing-health-records)
- [iPhone User Guide, Health section](https://support.apple.com/en-au/guide/iphone/toc)

"Not possible" for Medical ID, Health Sharing, sleep schedules and organ donor registration means I found no type or method for them in the pages above. Apple does not publish a list of what it withholds.
