// swift-tools-version:5.9
import PackageDescription

// Each stage of the trophy pipeline lives in its own module so you can test
// or swap it without touching the others.
//
//   capture -> masking -> keypoints -> fitting -> coloring -> export
//
// PolyCatchCore holds the shared value types every stage speaks.
let package = Package(
    name: "PolyCatchKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(
            name: "PolyCatchKit",
            targets: [
                "PolyCatchCore",
                "CaptureStage",
                "MaskingStage",
                "KeypointStage",
                "FittingStage",
                "ColoringStage",
                "ExportStage",
                "TrophyPipeline",
            ]
        ),
    ],
    targets: [
        .target(name: "PolyCatchCore"),
        .target(name: "CaptureStage", dependencies: ["PolyCatchCore"]),
        .target(name: "MaskingStage", dependencies: ["PolyCatchCore"]),
        .target(name: "KeypointStage", dependencies: ["PolyCatchCore"]),
        .target(name: "FittingStage", dependencies: ["PolyCatchCore"]),
        .target(name: "ColoringStage", dependencies: ["PolyCatchCore"]),
        .target(name: "ExportStage", dependencies: ["PolyCatchCore"]),
        .target(
            name: "TrophyPipeline",
            dependencies: [
                "PolyCatchCore",
                "MaskingStage",
                "KeypointStage",
                "FittingStage",
                "ColoringStage",
            ]
        ),
    ]
)
