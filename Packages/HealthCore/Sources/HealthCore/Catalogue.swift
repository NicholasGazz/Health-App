/// Every metric that is one number a day.
///
/// Smallest changes for sleep, resting heart rate, overnight HRV, weight, steps and cardio fitness are from
/// docs/phase1/methods.md. All the others are judgement, because no published figure was found. The owner can edit any of them.
extension Metric {
    // MARK: Sleep
    public static let sleep = Metric("sleep", "Sleep", .minutes, .night(.asleep), .absolute(20), in: .sleep, symbol: "moon", apple: .sleep)
    public static let bedtime = Metric("bedtime", "Bedtime", .minutes, .night(.bedtime), .absolute(20), in: .sleep, symbol: "clock", apple: .sleep)
    public static let wakeTime = Metric("wakeTime", "Wake time", .minutes, .night(.wakeTime), .absolute(20), in: .sleep, symbol: "sunrise", apple: .sleep)
    public static let timeAwake = Metric("timeAwake", "Time awake", .minutes, .night(.awake), .absolute(10), in: .sleep, symbol: "sun.max", apple: .sleep)
    public static let deepSleep = Metric("deepSleep", "Deep sleep", .minutes, .night(.stage(.deep)), .absolute(15), in: .sleep, symbol: "moon.zzz", apple: .sleep)
    public static let coreSleep = Metric("coreSleep", "Core sleep", .minutes, .night(.stage(.core)), .absolute(15), in: .sleep, symbol: "moon.zzz", apple: .sleep)
    public static let remSleep = Metric("remSleep", "REM sleep", .minutes, .night(.stage(.rem)), .absolute(15), in: .sleep, symbol: "moon.zzz", apple: .sleep)
    public static let wristTemperature = Metric("wristTemperature", "Sleeping wrist temperature", .celsius, .average, .absolute(0.3), in: .sleep, short: "Wrist temp", decimals: 1, symbol: "thermometer.medium", apple: .quantity("appleSleepingWristTemperature", unit: "degC"), readOnly: true)
    public static let breathingDisturbances = Metric("breathingDisturbances", "Breathing disturbances", .count, .average, .absolute(2), in: .sleep, short: "Disturbances", decimals: 1, symbol: "lungs", apple: .quantity("appleSleepingBreathingDisturbances", unit: "count"))

    // MARK: Heart
    public static let restingHeartRate = Metric("restingHeartRate", "Resting heart rate", .beatsPerMinute, .average, .absolute(3), in: .heart, short: "Resting HR", symbol: "heart", apple: .quantity("restingHeartRate", unit: "count/min"))
    public static let overnightHRV = Metric("overnightHRV", "Overnight HRV", .milliseconds, .averageAsleep, .relative(0.15), in: .heart, symbol: "waveform.path.ecg", apple: .quantity("heartRateVariabilitySDNN", unit: "ms"))
    public static let allDayHRV = Metric("allDayHRV", "All-day HRV", .milliseconds, .average, .relative(0.15), in: .heart, symbol: "waveform.path.ecg", apple: .quantity("heartRateVariabilitySDNN", unit: "ms"))
    public static let heartRate = Metric("heartRate", "Heart rate", .beatsPerMinute, .average, .absolute(4), in: .heart, symbol: "heart.fill", apple: .quantity("heartRate", unit: "count/min"))
    public static let walkingHeartRate = Metric("walkingHeartRate", "Walking heart rate", .beatsPerMinute, .average, .absolute(4), in: .heart, short: "Walking HR", symbol: "figure.walk", apple: .quantity("walkingHeartRateAverage", unit: "count/min"), readOnly: true)
    public static let heartRateRecovery = Metric("heartRateRecovery", "Heart rate recovery", .beatsPerMinute, .average, .absolute(4), in: .heart, short: "HR recovery", symbol: "arrow.down.heart", apple: .quantity("heartRateRecoveryOneMinute", unit: "count/min"))
    public static let systolic = Metric("systolic", "Blood pressure", .mercury, .average, .absolute(5), in: .heart, symbol: "drop", apple: .quantity("bloodPressureSystolic", unit: "mmHg"), pairedWith: "diastolic")
    public static let diastolic = Metric("diastolic", "Blood pressure, lower number", .mercury, .average, .absolute(4), in: .heart, short: "Lower number", symbol: "drop", apple: .quantity("bloodPressureDiastolic", unit: "mmHg"))
    public static let afibBurden = Metric("afibBurden", "AFib burden", .percent, .average, .absolute(1), in: .heart, decimals: 1, symbol: "waveform.path.ecg.rectangle", apple: .quantity("atrialFibrillationBurden", unit: "%", scale: 100), readOnly: true)
    public static let cardioFitness = Metric("cardioFitness", "Cardio fitness", .oxygenUptake, .average, .absolute(2), in: .heart, decimals: 1, symbol: "figure.run", apple: .quantity("vo2Max", unit: "ml/(kg*min)"))

    // MARK: Vitals
    public static let peripheralPerfusion = Metric("peripheralPerfusion", "Peripheral perfusion index", .percent, .average, .relative(0.15), in: .vitals, short: "Perfusion", decimals: 1, symbol: "hand.raised", apple: .quantity("peripheralPerfusionIndex", unit: "%", scale: 100))
    public static let bodyTemperature = Metric("bodyTemperature", "Body temperature", .celsius, .average, .absolute(0.3), in: .vitals, decimals: 1, symbol: "thermometer.medium", apple: .quantity("bodyTemperature", unit: "degC"))

    // MARK: Activity
    public static let steps = Metric("steps", "Steps", .count, .total, .absolute(1000), in: .activity, symbol: "shoeprints.fill", apple: .quantity("stepCount", unit: "count"))
    public static let distance = Metric("distance", "Walking and running distance", .kilometres, .total, .absolute(0.7), in: .activity, short: "Distance", decimals: 1, symbol: "map", apple: .quantity("distanceWalkingRunning", unit: "km"))
    public static let activeEnergy = Metric("activeEnergy", "Active energy", .kilocalories, .total, .absolute(75), in: .activity, symbol: "bolt", apple: .quantity("activeEnergyBurned", unit: "kcal"))
    public static let restingEnergy = Metric("restingEnergy", "Resting energy", .kilocalories, .total, .absolute(75), in: .activity, symbol: "bolt.slash", apple: .quantity("basalEnergyBurned", unit: "kcal"))
    public static let exercise = Metric("exercise", "Exercise", .minutes, .total, .absolute(10), in: .activity, symbol: "figure.mixed.cardio", apple: .quantity("appleExerciseTime", unit: "min"))
    public static let moveTime = Metric("moveTime", "Move time", .minutes, .total, .absolute(10), in: .activity, symbol: "figure.walk.motion", apple: .quantity("appleMoveTime", unit: "min"))
    public static let standTime = Metric("standTime", "Stand time", .minutes, .total, .absolute(15), in: .activity, symbol: "figure.stand", apple: .quantity("appleStandTime", unit: "min"))
    public static let flights = Metric("flights", "Flights climbed", .count, .total, .absolute(3), in: .activity, short: "Flights", symbol: "figure.stairs", apple: .quantity("flightsClimbed", unit: "count"))
    public static let cyclingDistance = Metric("cyclingDistance", "Cycling distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.outdoor.cycle", apple: .quantity("distanceCycling", unit: "km"))
    public static let swimmingDistance = Metric("swimmingDistance", "Swimming distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.pool.swim", apple: .quantity("distanceSwimming", unit: "km"))
    public static let downhillDistance = Metric("downhillDistance", "Downhill snow sports distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.skiing.downhill", apple: .quantity("distanceDownhillSnowSports", unit: "km"))
    public static let crossCountryDistance = Metric("crossCountryDistance", "Cross-country skiing distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.skiing.crosscountry", apple: .quantity("distanceCrossCountrySkiing", unit: "km"))
    public static let paddleDistance = Metric("paddleDistance", "Paddle sports distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "oar.2.crossed", apple: .quantity("distancePaddleSports", unit: "km"))
    public static let rowingDistance = Metric("rowingDistance", "Rowing distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.rower", apple: .quantity("distanceRowing", unit: "km"))
    public static let skatingDistance = Metric("skatingDistance", "Skating distance", .kilometres, .total, .relative(0.1), in: .activity, decimals: 1, symbol: "figure.skating", apple: .quantity("distanceSkatingSports", unit: "km"))
    public static let swimmingStrokes = Metric("swimmingStrokes", "Swimming strokes", .count, .total, .relative(0.1), in: .activity, symbol: "figure.pool.swim", apple: .quantity("swimmingStrokeCount", unit: "count"))
    public static let runningSpeed = Metric("runningSpeed", "Running speed", .kilometresPerHour, .average, .absolute(0.4), in: .activity, decimals: 1, symbol: "figure.run", apple: .quantity("runningSpeed", unit: "km/hr"))
    public static let runningPower = Metric("runningPower", "Running power", .watts, .average, .relative(0.05), in: .activity, symbol: "figure.run", apple: .quantity("runningPower", unit: "W"))
    public static let runningStride = Metric("runningStride", "Running stride length", .metres, .average, .absolute(0.05), in: .activity, short: "Stride length", decimals: 2, symbol: "figure.run", apple: .quantity("runningStrideLength", unit: "m"))
    public static let runningGroundContact = Metric("runningGroundContact", "Running ground contact time", .milliseconds, .average, .absolute(8), in: .activity, short: "Ground contact", symbol: "figure.run", apple: .quantity("runningGroundContactTime", unit: "ms"))
    public static let runningOscillation = Metric("runningOscillation", "Running vertical movement", .centimetres, .average, .absolute(0.5), in: .activity, short: "Vertical movement", decimals: 1, symbol: "figure.run", apple: .quantity("runningVerticalOscillation", unit: "cm"))
    public static let cyclingSpeed = Metric("cyclingSpeed", "Cycling speed", .kilometresPerHour, .average, .absolute(1), in: .activity, decimals: 1, symbol: "figure.outdoor.cycle", apple: .quantity("cyclingSpeed", unit: "km/hr"))
    public static let cyclingPower = Metric("cyclingPower", "Cycling power", .watts, .average, .relative(0.05), in: .activity, symbol: "figure.outdoor.cycle", apple: .quantity("cyclingPower", unit: "W"))
    public static let cyclingCadence = Metric("cyclingCadence", "Cycling cadence", .perMinute, .average, .absolute(3), in: .activity, symbol: "figure.outdoor.cycle", apple: .quantity("cyclingCadence", unit: "count/min"))
    public static let cyclingThreshold = Metric("cyclingThreshold", "Cycling threshold power", .watts, .average, .relative(0.05), in: .activity, symbol: "figure.outdoor.cycle", apple: .quantity("cyclingFunctionalThresholdPower", unit: "W"))
    public static let crossCountrySpeed = Metric("crossCountrySpeed", "Cross-country skiing speed", .kilometresPerHour, .average, .relative(0.05), in: .activity, decimals: 1, symbol: "speedometer", apple: .quantity("crossCountrySkiingSpeed", unit: "km/hr"))
    public static let paddleSpeed = Metric("paddleSpeed", "Paddle sports speed", .kilometresPerHour, .average, .relative(0.05), in: .activity, decimals: 1, symbol: "speedometer", apple: .quantity("paddleSportsSpeed", unit: "km/hr"))
    public static let rowingSpeed = Metric("rowingSpeed", "Rowing speed", .kilometresPerHour, .average, .relative(0.05), in: .activity, decimals: 1, symbol: "speedometer", apple: .quantity("rowingSpeed", unit: "km/hr"))
    public static let workoutEffort = Metric("workoutEffort", "Workout effort", .effort, .average, .absolute(1), in: .activity, symbol: "gauge.medium", apple: .quantity("workoutEffortScore", unit: "appleEffortScore"))
    public static let estimatedEffort = Metric("estimatedEffort", "Estimated workout effort", .effort, .average, .absolute(1), in: .activity, symbol: "gauge.medium", apple: .quantity("estimatedWorkoutEffortScore", unit: "appleEffortScore"))
    public static let physicalEffort = Metric("physicalEffort", "Physical effort", .energyRate, .average, .absolute(0.3), in: .activity, decimals: 1, symbol: "gauge.medium", apple: .quantity("physicalEffort", unit: "kcal/(kg*hr)"))
    public static let standHours = Metric("standHours", "Stand hours", .count, .total, .absolute(1), in: .activity, symbol: "figure.stand", apple: .category("appleStandHour", .times))

    // MARK: Body
    public static let weight = Metric("weight", "Weight", .kilograms, .average, .relative(0.005), in: .body, decimals: 1, symbol: "scalemass", apple: .quantity("bodyMass", unit: "kg"))
    public static let bodyMassIndex = Metric("bodyMassIndex", "Body mass index", .count, .average, .relative(0.005), in: .body, short: "BMI", decimals: 1, symbol: "person", apple: .quantity("bodyMassIndex", unit: "count"))
    public static let bodyFat = Metric("bodyFat", "Body fat", .percent, .average, .absolute(1), in: .body, decimals: 1, symbol: "percent", apple: .quantity("bodyFatPercentage", unit: "%", scale: 100))
    public static let leanMass = Metric("leanMass", "Lean body mass", .kilograms, .average, .relative(0.01), in: .body, short: "Lean mass", decimals: 1, symbol: "figure.arms.open", apple: .quantity("leanBodyMass", unit: "kg"))
    public static let waist = Metric("waist", "Waist", .centimetres, .average, .absolute(2), in: .body, symbol: "circle.dashed", apple: .quantity("waistCircumference", unit: "cm"))
    public static let hip = Metric("hip", "Hip", .centimetres, .average, .absolute(2), in: .body, symbol: "circle.dashed", apple: .quantity("hipCircumference", unit: "cm"), needsOS: 27.3)
    public static let height = Metric("height", "Height", .centimetres, .average, .absolute(1), in: .body, symbol: "ruler", apple: .quantity("height", unit: "cm"))

    // MARK: Respiratory
    public static let respiratoryRate = Metric("respiratoryRate", "Respiratory rate", .breathsPerMinute, .averageAsleep, .absolute(1), in: .respiratory, decimals: 1, symbol: "lungs", apple: .quantity("respiratoryRate", unit: "count/min"))
    public static let bloodOxygen = Metric("bloodOxygen", "Blood oxygen", .percent, .average, .absolute(1), in: .respiratory, symbol: "drop", apple: .quantity("oxygenSaturation", unit: "%", scale: 100))
    public static let sixMinuteWalk = Metric("sixMinuteWalk", "Six-minute walk", .metres, .average, .absolute(30), in: .respiratory, symbol: "figure.walk", apple: .quantity("sixMinuteWalkTestDistance", unit: "m"))
    public static let forcedVitalCapacity = Metric("forcedVitalCapacity", "Forced vital capacity", .litres, .average, .relative(0.05), in: .respiratory, decimals: 2, symbol: "lungs", apple: .quantity("forcedVitalCapacity", unit: "L"))
    public static let forcedExpiratoryVolume = Metric("forcedExpiratoryVolume", "Forced expiratory volume, 1 second", .litres, .average, .relative(0.05), in: .respiratory, short: "FEV1", decimals: 2, symbol: "lungs", apple: .quantity("forcedExpiratoryVolume1", unit: "L"))
    public static let peakFlow = Metric("peakFlow", "Peak flow", .litresPerMinute, .average, .relative(0.05), in: .respiratory, symbol: "lungs", apple: .quantity("peakExpiratoryFlowRate", unit: "L/min"))
    public static let inhalerUses = Metric("inhalerUses", "Inhaler uses", .count, .total, .absolute(1), in: .respiratory, symbol: "inhaler", apple: .quantity("inhalerUsage", unit: "count"))

    // MARK: Lab
    public static let bloodGlucose = Metric("bloodGlucose", "Blood glucose", .glucose, .average, .absolute(0.5), in: .lab, decimals: 1, symbol: "drop.fill", apple: .quantity("bloodGlucose", unit: "mmol<180.1558800000541>/L"))
    public static let insulin = Metric("insulin", "Insulin", .internationalUnits, .total, .relative(0.1), in: .lab, decimals: 1, symbol: "syringe", apple: .quantity("insulinDelivery", unit: "IU"))
    public static let bloodAlcohol = Metric("bloodAlcohol", "Blood alcohol", .percent, .average, .absolute(0.01), in: .lab, decimals: 3, symbol: "drop", apple: .quantity("bloodAlcoholContent", unit: "%", scale: 100))
    public static let skinConductance = Metric("skinConductance", "Skin conductance", .microsiemens, .average, .relative(0.15), in: .lab, decimals: 1, symbol: "hand.raised", apple: .quantity("electrodermalActivity", unit: "mcS"))

    // MARK: Mobility
    public static let falls = Metric("falls", "Falls", .count, .total, .absolute(1), in: .mobility, symbol: "figure.fall", apple: .quantity("numberOfTimesFallen", unit: "count"))
    public static let walkingSpeed = Metric("walkingSpeed", "Walking speed", .kilometresPerHour, .average, .absolute(0.2), in: .mobility, decimals: 1, symbol: "figure.walk", apple: .quantity("walkingSpeed", unit: "km/hr"))
    public static let stepLength = Metric("stepLength", "Step length", .centimetres, .average, .absolute(3), in: .mobility, symbol: "ruler", apple: .quantity("walkingStepLength", unit: "cm"))
    public static let walkingAsymmetry = Metric("walkingAsymmetry", "Walking asymmetry", .percent, .average, .absolute(2), in: .mobility, short: "Asymmetry", decimals: 1, symbol: "figure.walk", apple: .quantity("walkingAsymmetryPercentage", unit: "%", scale: 100))
    public static let doubleSupport = Metric("doubleSupport", "Double support time", .percent, .average, .absolute(1.5), in: .mobility, short: "Double support", decimals: 1, symbol: "figure.walk", apple: .quantity("walkingDoubleSupportPercentage", unit: "%", scale: 100))
    public static let walkingSteadiness = Metric("walkingSteadiness", "Walking steadiness", .percent, .average, .absolute(5), in: .mobility, short: "Steadiness", symbol: "figure.walk", apple: .quantity("appleWalkingSteadiness", unit: "%", scale: 100), readOnly: true)
    public static let stairsUp = Metric("stairsUp", "Stair speed, up", .metresPerSecond, .average, .relative(0.08), in: .mobility, short: "Stairs up", decimals: 2, symbol: "figure.stairs", apple: .quantity("stairAscentSpeed", unit: "m/s"))
    public static let stairsDown = Metric("stairsDown", "Stair speed, down", .metresPerSecond, .average, .relative(0.08), in: .mobility, short: "Stairs down", decimals: 2, symbol: "figure.stairs", apple: .quantity("stairDescentSpeed", unit: "m/s"))

    // MARK: Hearing
    public static let headphoneSound = Metric("headphoneSound", "Headphone sound level", .decibels, .average, .absolute(3), in: .hearing, short: "Headphones", symbol: "headphones", apple: .quantity("headphoneAudioExposure", unit: "dBASPL"))
    public static let environmentSound = Metric("environmentSound", "Environmental sound level", .decibels, .average, .absolute(3), in: .hearing, short: "Surroundings", symbol: "ear", apple: .quantity("environmentalAudioExposure", unit: "dBASPL"))
    public static let soundReduction = Metric("soundReduction", "Sound reduction", .decibels, .average, .absolute(3), in: .hearing, symbol: "ear.badge.waveform", apple: .quantity("environmentalSoundReduction", unit: "dBASPL"))

    // MARK: Wellbeing
    public static let mindfulMinutes = Metric("mindfulMinutes", "Mindful minutes", .minutes, .total, .absolute(5), in: .wellbeing, symbol: "brain.head.profile", apple: .category("mindfulSession", .minutes))
    public static let daylight = Metric("daylight", "Time in daylight", .minutes, .total, .absolute(20), in: .wellbeing, short: "Daylight", symbol: "sun.max", apple: .quantity("timeInDaylight", unit: "min"))

    // MARK: Nutrition
    public static let energyEaten = Metric("energyEaten", "Energy eaten", .kilocalories, .total, .relative(0.1), in: .nutrition, symbol: "fork.knife", apple: .quantity("dietaryEnergyConsumed", unit: "kcal"))
    public static let protein = Metric("protein", "Protein", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryProtein", unit: "g"))
    public static let carbohydrate = Metric("carbohydrate", "Carbohydrate", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryCarbohydrates", unit: "g"))
    public static let fibre = Metric("fibre", "Fibre", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFiber", unit: "g"))
    public static let sugar = Metric("sugar", "Sugar", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietarySugar", unit: "g"))
    public static let fat = Metric("fat", "Fat", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFatTotal", unit: "g"))
    public static let saturatedFat = Metric("saturatedFat", "Saturated fat", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFatSaturated", unit: "g"))
    public static let monounsaturatedFat = Metric("monounsaturatedFat", "Monounsaturated fat", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFatMonounsaturated", unit: "g"))
    public static let polyunsaturatedFat = Metric("polyunsaturatedFat", "Polyunsaturated fat", .grams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFatPolyunsaturated", unit: "g"))
    public static let dietaryCholesterol = Metric("dietaryCholesterol", "Cholesterol eaten", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryCholesterol", unit: "mg"))
    public static let sodium = Metric("sodium", "Sodium", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietarySodium", unit: "mg"))
    public static let potassium = Metric("potassium", "Potassium", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryPotassium", unit: "mg"))
    public static let water = Metric("water", "Water", .millilitres, .total, .relative(0.1), in: .nutrition, symbol: "waterbottle", apple: .quantity("dietaryWater", unit: "mL"))
    public static let caffeine = Metric("caffeine", "Caffeine", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "cup.and.saucer", apple: .quantity("dietaryCaffeine", unit: "mg"))
    public static let calcium = Metric("calcium", "Calcium", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryCalcium", unit: "mg"))
    public static let chloride = Metric("chloride", "Chloride", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryChloride", unit: "mg"))
    public static let iron = Metric("iron", "Iron", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryIron", unit: "mg"))
    public static let magnesium = Metric("magnesium", "Magnesium", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryMagnesium", unit: "mg"))
    public static let phosphorus = Metric("phosphorus", "Phosphorus", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryPhosphorus", unit: "mg"))
    public static let zinc = Metric("zinc", "Zinc", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryZinc", unit: "mg"))
    public static let copper = Metric("copper", "Copper", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryCopper", unit: "mg"))
    public static let manganese = Metric("manganese", "Manganese", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryManganese", unit: "mg"))
    public static let chromium = Metric("chromium", "Chromium", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryChromium", unit: "mcg"))
    public static let iodine = Metric("iodine", "Iodine", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryIodine", unit: "mcg"))
    public static let molybdenum = Metric("molybdenum", "Molybdenum", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryMolybdenum", unit: "mcg"))
    public static let selenium = Metric("selenium", "Selenium", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietarySelenium", unit: "mcg"))
    public static let biotin = Metric("biotin", "Biotin", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryBiotin", unit: "mcg"))
    public static let folate = Metric("folate", "Folate", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryFolate", unit: "mcg"))
    public static let vitaminA = Metric("vitaminA", "Vitamin A", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryVitaminA", unit: "mcg"))
    public static let thiamin = Metric("thiamin", "Thiamin (B1)", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryThiamin", unit: "mg"))
    public static let riboflavin = Metric("riboflavin", "Riboflavin (B2)", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryRiboflavin", unit: "mg"))
    public static let niacin = Metric("niacin", "Niacin (B3)", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryNiacin", unit: "mg"))
    public static let pantothenicAcid = Metric("pantothenicAcid", "Pantothenic acid (B5)", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryPantothenicAcid", unit: "mg"))
    public static let vitaminB6 = Metric("vitaminB6", "Vitamin B6", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryVitaminB6", unit: "mg"))
    public static let vitaminB12 = Metric("vitaminB12", "Vitamin B12", .micrograms, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryVitaminB12", unit: "mcg"))
    public static let vitaminC = Metric("vitaminC", "Vitamin C", .milligrams, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryVitaminC", unit: "mg"))
    public static let vitaminD = Metric("vitaminD", "Vitamin D", .micrograms, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryVitaminD", unit: "mcg"))
    public static let vitaminE = Metric("vitaminE", "Vitamin E", .milligrams, .total, .relative(0.1), in: .nutrition, decimals: 1, symbol: "leaf", apple: .quantity("dietaryVitaminE", unit: "mg"))
    public static let vitaminK = Metric("vitaminK", "Vitamin K", .micrograms, .total, .relative(0.1), in: .nutrition, symbol: "leaf", apple: .quantity("dietaryVitaminK", unit: "mcg"))
    public static let alcohol = Metric("alcohol", "Alcoholic drinks", .drinks, .total, .absolute(1), in: .nutrition, short: "Alcohol", decimals: 1, symbol: "wineglass", apple: .quantity("numberOfAlcoholicBeverages", unit: "count"))

    // MARK: Symptoms
    public static let abdominalCramps = Metric("abdominalCramps", "Abdominal cramps", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("abdominalCramps", .times))
    public static let acne = Metric("acne", "Acne", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("acne", .times))
    public static let appetiteChanges = Metric("appetiteChanges", "Appetite changes", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("appetiteChanges", .times))
    public static let bladderIncontinence = Metric("bladderIncontinence", "Bladder incontinence", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("bladderIncontinence", .times))
    public static let bloating = Metric("bloating", "Bloating", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("bloating", .times))
    public static let breastPain = Metric("breastPain", "Breast pain", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("breastPain", .times))
    public static let chestTightnessOrPain = Metric("chestTightnessOrPain", "Chest tightness or pain", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("chestTightnessOrPain", .times))
    public static let chills = Metric("chills", "Chills", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("chills", .times))
    public static let constipation = Metric("constipation", "Constipation", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("constipation", .times))
    public static let coughing = Metric("coughing", "Coughing", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("coughing", .times))
    public static let diarrhea = Metric("diarrhea", "Diarrhoea", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("diarrhea", .times))
    public static let dizziness = Metric("dizziness", "Dizziness", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("dizziness", .times))
    public static let drySkin = Metric("drySkin", "Dry skin", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("drySkin", .times))
    public static let fainting = Metric("fainting", "Fainting", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("fainting", .times))
    public static let fatigue = Metric("fatigue", "Fatigue", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("fatigue", .times))
    public static let fever = Metric("fever", "Fever", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("fever", .times))
    public static let generalizedBodyAche = Metric("generalizedBodyAche", "Body ache", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("generalizedBodyAche", .times))
    public static let hairLoss = Metric("hairLoss", "Hair loss", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("hairLoss", .times))
    public static let headache = Metric("headache", "Headache", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("headache", .times))
    public static let heartburn = Metric("heartburn", "Heartburn", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("heartburn", .times))
    public static let hotFlashes = Metric("hotFlashes", "Hot flushes", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("hotFlashes", .times))
    public static let lossOfSmell = Metric("lossOfSmell", "Loss of smell", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("lossOfSmell", .times))
    public static let lossOfTaste = Metric("lossOfTaste", "Loss of taste", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("lossOfTaste", .times))
    public static let lowerBackPain = Metric("lowerBackPain", "Lower back pain", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("lowerBackPain", .times))
    public static let memoryLapse = Metric("memoryLapse", "Memory lapse", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("memoryLapse", .times))
    public static let moodChanges = Metric("moodChanges", "Mood changes", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("moodChanges", .times))
    public static let nausea = Metric("nausea", "Nausea", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("nausea", .times))
    public static let nightSweats = Metric("nightSweats", "Night sweats", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("nightSweats", .times))
    public static let pelvicPain = Metric("pelvicPain", "Pelvic pain", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("pelvicPain", .times))
    public static let rapidPoundingOrFlutteringHeartbeat = Metric("rapidPoundingOrFlutteringHeartbeat", "Rapid or fluttering heartbeat", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("rapidPoundingOrFlutteringHeartbeat", .times))
    public static let runnyNose = Metric("runnyNose", "Runny nose", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("runnyNose", .times))
    public static let shortnessOfBreath = Metric("shortnessOfBreath", "Shortness of breath", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("shortnessOfBreath", .times))
    public static let sinusCongestion = Metric("sinusCongestion", "Sinus congestion", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("sinusCongestion", .times))
    public static let skippedHeartbeat = Metric("skippedHeartbeat", "Skipped heartbeat", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("skippedHeartbeat", .times))
    public static let sleepChanges = Metric("sleepChanges", "Sleep changes", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("sleepChanges", .times))
    public static let soreThroat = Metric("soreThroat", "Sore throat", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("soreThroat", .times))
    public static let vaginalDryness = Metric("vaginalDryness", "Vaginal dryness", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("vaginalDryness", .times))
    public static let vomiting = Metric("vomiting", "Vomiting", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("vomiting", .times))
    public static let wheezing = Metric("wheezing", "Wheezing", .count, .total, .absolute(1), in: .symptoms, symbol: "bandage", apple: .category("wheezing", .times))

    // MARK: Cycle
    public static let menstrualFlow = Metric("menstrualFlow", "Period", .count, .total, .absolute(1), in: .cycle, symbol: "drop", apple: .category("menstrualFlow", .times))
    public static let intermenstrualBleeding = Metric("intermenstrualBleeding", "Spotting", .count, .total, .absolute(1), in: .cycle, symbol: "drop", apple: .category("intermenstrualBleeding", .times))
    public static let basalBodyTemperature = Metric("basalBodyTemperature", "Basal body temperature", .celsius, .average, .absolute(0.2), in: .cycle, decimals: 2, symbol: "thermometer.medium", apple: .quantity("basalBodyTemperature", unit: "degC"))

    // MARK: Wheelchair
    public static let wheelchairPushes = Metric("wheelchairPushes", "Wheelchair pushes", .count, .total, .relative(0.1), in: .wheelchair, symbol: "figure.roll", apple: .quantity("pushCount", unit: "count"))
    public static let wheelchairDistance = Metric("wheelchairDistance", "Wheelchair distance", .kilometres, .total, .relative(0.1), in: .wheelchair, decimals: 1, symbol: "figure.roll", apple: .quantity("distanceWheelchair", unit: "km"))

    // MARK: Other
    public static let uvExposure = Metric("uvExposure", "UV exposure", .count, .average, .absolute(1), in: .other, symbol: "sun.max.trianglebadge.exclamationmark", apple: .quantity("uvExposure", unit: "count"))
    public static let waterDepth = Metric("waterDepth", "Water depth", .metres, .average, .absolute(1), in: .other, decimals: 1, symbol: "water.waves", apple: .quantity("underwaterDepth", unit: "m"))
    public static let waterTemperature = Metric("waterTemperature", "Water temperature", .celsius, .average, .absolute(1), in: .other, decimals: 1, symbol: "water.waves", apple: .quantity("waterTemperature", unit: "degC"))
    public static let handwashing = Metric("handwashing", "Handwashing", .minutes, .total, .absolute(1), in: .other, decimals: 1, symbol: "hands.and.sparkles", apple: .category("handwashingEvent", .minutes))
    public static let toothbrushing = Metric("toothbrushing", "Toothbrushing", .minutes, .total, .absolute(1), in: .other, decimals: 1, symbol: "mouth", apple: .category("toothbrushingEvent", .minutes))

    private static let sleepMetrics: [Metric] = [
        .sleep, .bedtime, .wakeTime, .timeAwake, .deepSleep, .coreSleep, .remSleep, .wristTemperature, .breathingDisturbances,
    ]
    private static let heartMetrics: [Metric] = [
        .restingHeartRate, .overnightHRV, .allDayHRV, .heartRate, .walkingHeartRate, .heartRateRecovery, .systolic, .diastolic,
        .afibBurden, .cardioFitness,
    ]
    private static let vitalsMetrics: [Metric] = [
        .peripheralPerfusion, .bodyTemperature,
    ]
    private static let activityMetrics: [Metric] = [
        .steps, .distance, .activeEnergy, .restingEnergy, .exercise, .moveTime, .standTime, .flights, .cyclingDistance,
        .swimmingDistance, .downhillDistance, .crossCountryDistance, .paddleDistance, .rowingDistance, .skatingDistance,
        .swimmingStrokes, .runningSpeed, .runningPower, .runningStride, .runningGroundContact, .runningOscillation,
        .cyclingSpeed, .cyclingPower, .cyclingCadence, .cyclingThreshold, .crossCountrySpeed, .paddleSpeed, .rowingSpeed,
        .workoutEffort, .estimatedEffort, .physicalEffort, .standHours,
    ]
    private static let bodyMetrics: [Metric] = [
        .weight, .bodyMassIndex, .bodyFat, .leanMass, .waist, .hip, .height,
    ]
    private static let respiratoryMetrics: [Metric] = [
        .respiratoryRate, .bloodOxygen, .sixMinuteWalk, .forcedVitalCapacity, .forcedExpiratoryVolume, .peakFlow, .inhalerUses,
    ]
    private static let labMetrics: [Metric] = [
        .bloodGlucose, .insulin, .bloodAlcohol, .skinConductance,
    ]
    private static let mobilityMetrics: [Metric] = [
        .falls, .walkingSpeed, .stepLength, .walkingAsymmetry, .doubleSupport, .walkingSteadiness, .stairsUp, .stairsDown,
    ]
    private static let hearingMetrics: [Metric] = [
        .headphoneSound, .environmentSound, .soundReduction,
    ]
    private static let wellbeingMetrics: [Metric] = [
        .mindfulMinutes, .daylight,
    ]
    private static let nutritionMetrics: [Metric] = [
        .energyEaten, .protein, .carbohydrate, .fibre, .sugar, .fat, .saturatedFat, .monounsaturatedFat, .polyunsaturatedFat,
        .dietaryCholesterol, .sodium, .potassium, .water, .caffeine, .calcium, .chloride, .iron, .magnesium, .phosphorus, .zinc,
        .copper, .manganese, .chromium, .iodine, .molybdenum, .selenium, .biotin, .folate, .vitaminA, .thiamin, .riboflavin,
        .niacin, .pantothenicAcid, .vitaminB6, .vitaminB12, .vitaminC, .vitaminD, .vitaminE, .vitaminK, .alcohol,
    ]
    private static let symptomsMetrics: [Metric] = [
        .abdominalCramps, .acne, .appetiteChanges, .bladderIncontinence, .bloating, .breastPain, .chestTightnessOrPain, .chills,
        .constipation, .coughing, .diarrhea, .dizziness, .drySkin, .fainting, .fatigue, .fever, .generalizedBodyAche, .hairLoss,
        .headache, .heartburn, .hotFlashes, .lossOfSmell, .lossOfTaste, .lowerBackPain, .memoryLapse, .moodChanges, .nausea,
        .nightSweats, .pelvicPain, .rapidPoundingOrFlutteringHeartbeat, .runnyNose, .shortnessOfBreath, .sinusCongestion,
        .skippedHeartbeat, .sleepChanges, .soreThroat, .vaginalDryness, .vomiting, .wheezing,
    ]
    private static let cycleMetrics: [Metric] = [
        .menstrualFlow, .intermenstrualBleeding, .basalBodyTemperature,
    ]
    private static let wheelchairMetrics: [Metric] = [
        .wheelchairPushes, .wheelchairDistance,
    ]
    private static let otherMetrics: [Metric] = [
        .uvExposure, .waterDepth, .waterTemperature, .handwashing, .toothbrushing,
    ]

    public static let all: [Metric] = sleepMetrics + heartMetrics + vitalsMetrics + activityMetrics + bodyMetrics
        + respiratoryMetrics + labMetrics + mobilityMetrics + hearingMetrics + wellbeingMetrics
        + nutritionMetrics + symptomsMetrics + cycleMetrics + wheelchairMetrics + otherMetrics
    public static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// Apple number types this app does not show, and why.
    public static let leftOut: [String: String] = [
        "nikeFuel": "Discontinued by Nike.",
        "heartRateVariabilityRMSSD": "A second HRV measure from iOS 27 that needs its own testing.",
    ]
}
