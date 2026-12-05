import Foundation

/// Every line of in-app copy lives here so it's easy to keep the voice
/// consistent and lint it in tests. Talk like a buddy on the dock.
public enum Copy {
    // Shelf
    public static let appName = "Poly Catch"
    public static let shelfTitle = "Trophy Shelf"
    public static let shelfEmptyTitle = "Your shelf's looking lonely"
    public static let shelfEmptyBody = "Go land something. Snap it, let it go, and you'll get a shiny trophy here."
    public static let logCatchButton = "Log a Catch"
    public static let sortMenu = "Sort"
    public static let sortByDate = "Newest first"
    public static let sortBySpecies = "Species"
    public static let sortByLength = "Biggest first"
    public static let testTank = "Test Tank"

    // Capture
    public static let captureTitle = "Snap Your Fish"
    public static let captureHint = "Get the whole fish side on, nose to tail. One shot and you're done."
    public static let captureDepthOn = "LiDAR's on. You'll get a real length."
    public static let captureDepthOff = "No LiDAR on this phone, so you'll punch in the length yourself."
    public static let captureNoCamera = "No live camera here. Pick a photo instead."
    public static let capturePickPhoto = "Pick from your photos"
    public static let captureShutter = "Snap"
    public static let captureRelease = "Got it. Go ahead and let that fish swim."
    public static let cancel = "Cancel"
    public static let back = "Back"

    // Masking
    public static let maskTitle = "Cut Out the Fish"
    public static let maskHint = "Tap anything that isn't fish, like your hand. Tap again if you change your mind."
    public static let maskReset = "Start over"
    public static let maskNext = "Looks fishy, next"
    public static let maskWorking = "Finding your fish..."
    public static let maskEmpty = "Whoa, you cut out the whole fish. Tap a piece to bring it back."
    public static let maskPreview = "Your fish"

    // Keypoints
    public static let keypointTitle = "Line It Up"
    public static let keypointHint = "Drag any dot that's off. Nose, tail fork, back, belly, and eye."
    public static let keypointRedetect = "Auto place"
    public static let keypointNext = "Dots look right"

    // Details
    public static let detailsTitle = "Brag Details"
    public static let species = "Species"
    public static let length = "Length"
    public static let lengthInches = "Length (inches)"
    public static let lengthCentimeters = "Length (cm)"
    public static let lengthMeasured = "Measured with LiDAR"
    public static let lengthManual = "You'll need to type this one in"
    public static let weightEstimate = "Estimated weight"
    public static let weightDisclaimer = "It's math from your length, not a scale. Fat fish and skinny fish will vary."
    public static let date = "Caught"
    public static let location = "Spot"
    public static let locationNone = "No GPS fix yet. You can still save."
    public static let locationFound = "Spot saved"
    public static let lure = "Lure or bait"
    public static let lurePlaceholder = "Green pumpkin Senko, nightcrawler..."
    public static let weather = "Weather"
    public static let weatherPlaceholder = "Overcast, light chop, 62F"
    public static let notes = "Notes"
    public static let notesPlaceholder = "Anything you want to remember"
    public static let buildTrophy = "Build my trophy"

    // Building
    public static let buildingSteps = [
        "Measuring your monster...",
        "Folding the polygons...",
        "Painting every facet...",
        "Polishing the pedestal...",
    ]
    public static let buildFailed = "That one slipped off the hook. Try adjusting the dots and build again."

    // Detail
    public static let viewInAR = "See it on your table"
    public static let exportUSDZ = "Export USDZ"
    public static let exportSTL = "Export STL for printing"
    public static let deleteCatch = "Release from shelf"
    public static let deleteConfirm = "Pull this trophy off your shelf? You can't undo it."
    public static let lengthLabel = "Length"
    public static let weightLabel = "Weight (est.)"
    public static let noModel = "This catch doesn't have a trophy yet."

    // Debug
    public static let testTankHint = "Run the full pipeline on bundled sample fish. Works fine in the simulator."
    public static let testTankRun = "Run pipeline"
    public static let testTankEdit = "Open in the editor"
    public static let testTankNoSamples = "No sample fish in the bundle. Run scripts/make_samples.py and rebuild."

    // Game layer
    public static let revealBanner = "New Catch!"
    public static let revealPB = "Personal Best!"
    public static let pbRibbon = "PB"
    public static let revealLevelUp = "Level Up!"
    public static let revealBadge = "Badge unlocked"
    public static let revealDone = "Put it on the shelf"
    public static let revealXP = "XP earned"
    public static let anglerLevel = "Level"
    public static let badgesTitle = "Your Badges"
    public static let badgesLocked = "Still out there. Go get it."
    public static let shelfStats = "Your Tackle Box"
    public static let statCatches = "Catches"
    public static let statSpecies = "Species"
    public static let statBiggest = "Biggest"
    public static let stepLabels = ["Snap", "Cut", "Dots", "Brag", "Build"]
    public static let tapHintFirst = "Psst. Tap your hand to cut it out."
    public static let dragHintFirst = "Grab a dot and drag it."

    // Settings
    public static let settingsTitle = "Tackle Settings"
    public static let settingsSound = "Sound effects"
    public static let settingsHaptics = "Haptics"
    public static let settingsHints = "Show the tips again"
    public static let settingsHintsDone = "Tips are back. You'll see them next catch."
    public static let settingsUnits = "Go metric (cm and kg)"
    public static let done = "Done"

    // Tank
    public static let tankTitle = "Your Tank"
    public static let tankEmpty = "Your tank's empty. Land a fish and it'll swim in here."
    public static let tankFeed = "Feed 'em"
    public static let tankHungry = "They're hungry"
    public static let tankFed = "Fed today"
    public static let tankTapHint = "Tap a fish to say hi. Pinch and drag to look around."
    public static let tankOpen = "Visit your tank"
    public static func tankCount(_ n: Int) -> String { n == 1 ? "1 fish swimming" : "\(n) fish swimming" }

    // Today
    public static let todayTitle = "Today on the Water"
    public static let questsTitle = "Daily Quests"
    public static let questsAllDone = "All quests done. You're a machine."
    public static let forecastTitle = "Bite Forecast"
    public static let forecastNow = "Prime time right now. Get out there."
    public static func forecastNext(_ time: String) -> String { "Next prime window at \(time)" }
    public static let streakNone = "Log a fish to start a streak"
    public static let streakAtRisk = "Log one today to keep it alive"
    public static let streakSafe = "You're good for today"
    public static func streakDays(_ n: Int) -> String { n == 1 ? "1 day streak" : "\(n) day streak" }

    /// All strings, for linting.
    public static var all: [String] {
        var out: [String] = [
            appName, shelfTitle, shelfEmptyTitle, shelfEmptyBody, logCatchButton, sortMenu, sortByDate,
            sortBySpecies, sortByLength, testTank, captureTitle, captureHint, captureDepthOn, captureDepthOff,
            captureNoCamera, capturePickPhoto, captureShutter, captureRelease, cancel, back, maskTitle, maskHint,
            maskReset, maskNext, maskWorking, maskEmpty, maskPreview, keypointTitle, keypointHint,
            keypointRedetect, keypointNext, detailsTitle, species, length, lengthInches, lengthCentimeters, lengthMeasured,
            lengthManual, weightEstimate, weightDisclaimer, date, location, locationNone, locationFound, lure,
            lurePlaceholder, weather, weatherPlaceholder, notes, notesPlaceholder, buildTrophy, buildFailed,
            viewInAR, exportUSDZ, exportSTL, deleteCatch, deleteConfirm, lengthLabel, weightLabel, noModel,
            testTankHint, testTankRun, testTankEdit, testTankNoSamples,
            revealBanner, revealPB, pbRibbon, revealLevelUp, revealBadge, revealDone, revealXP, anglerLevel, badgesTitle,
            badgesLocked, shelfStats, statCatches, statSpecies, statBiggest, tapHintFirst, dragHintFirst,
            settingsTitle, settingsSound, settingsHaptics, settingsHints, settingsHintsDone, settingsUnits, done,
        ]
        out += [tankTitle, tankEmpty, tankFeed, tankHungry, tankFed, tankTapHint, tankOpen, tankCount(1), tankCount(4),
                todayTitle, questsTitle, questsAllDone, forecastTitle, forecastNow, forecastNext("6:40 PM"),
                streakNone, streakAtRisk, streakSafe, streakDays(1), streakDays(5)]
        out += DailyQuests.catalogTitles
        out += BiteForecast.allMoonNames
        for rating in BiteForecast.Rating.allCases { out += [rating.title, rating.blurb] }
        out += buildingSteps
        out += stepLabels
        for species in Species.allCases { out += [species.displayName, species.tagline] }
        for rarity in Rarity.allCases { out.append(rarity.title) }
        for badge in Achievement.allCases { out += [badge.title, badge.detail] }
        for level in 1...12 { out.append(Progression.title(forLevel: level)) }
        return out
    }
}

/// Checks copy against the house rules: no em dashes, no emojis, no banned words.
public enum CopyLint {
    public static let bannedWords = [
        "delve", "utilize", "synergy", "robust", "seamless",
        "groundbreaking", "testament", "landscape", "tapestry",
    ]

    /// Returns a list of problems, empty if the string is clean.
    public static func problems(in text: String) -> [String] {
        var out: [String] = []
        if text.contains("\u{2014}") { out.append("em dash in: \(text)") }
        let lower = text.lowercased()
        for word in bannedWords where lower.contains(word) {
            out.append("banned word '\(word)' in: \(text)")
        }
        for scalar in text.unicodeScalars where scalar.properties.isEmojiPresentation {
            out.append("emoji in: \(text)")
            break
        }
        return out
    }
}
