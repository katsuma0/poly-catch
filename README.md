# Poly Catch

Snap your fish, let it go, and get a chunky low poly trophy for your shelf.

Poly Catch is an iOS 17+ fish logger. You take one side-on photo, and it turns
that into a video game style 3D model you can spin, drop on your kitchen table
in AR, or send to a 3D printer. It doesn't try to be realistic. It tries to be
fast, fun, and never look broken.

## Run it

Open `PolyCatch.xcodeproj` in Xcode 16 or newer and hit Run. Tests:

```bash
./scripts/test.sh
```

That picks the first iPhone simulator it finds. Set `SIM_ID` to force one.

No real fish handy? Tap the ladybug on the shelf to open the **Test Tank**. It
runs the full pipeline on bundled sample photos and works fine in the simulator.
"Open in the editor" from there lets you try tap-to-remove and dot dragging.

## How a photo becomes a trophy

Every stage is its own module in `Packages/PolyCatchKit`, with plain value types
going in and out, so you can test or swap any one without touching the rest.

| Stage | Module | In | Out |
| --- | --- | --- | --- |
| Capture | `CaptureStage` | ARKit frame or a picked photo | upright `CGImage` + optional `DepthFrame` |
| Masking | `MaskingStage` | photo | `MaskRegions` (instances + hand areas), your taps -> `BinaryMask` |
| Keypoints | `KeypointStage` | mask | `FishKeypoints`, outline, `BodyProfile` |
| Fitting | `FittingStage` | template + profile + length | mirrored `FishMesh` in meters |
| Coloring | `ColoringStage` | mesh + photo + mask | `FishMesh` with one flat color per face |
| Export | `ExportStage` | mesh | SceneKit scene, USDZ, STL, OBJ |

`PolyCatchCore` holds the shared types plus the length-weight math and depth
measurement. `TrophyPipeline` glues profile, fitting, and coloring together.

**Capture.** On LiDAR phones the photo and scene depth come from the same
`ARFrame`, so length is measured from real 3D points (nose to fork, then
converted to total length). Nothing heavy runs at capture time, so you can get
the fish back in the water.

**Masking.** `VNGenerateForegroundInstanceMaskRequest` splits the photo into
instances and `VNDetectHumanHandPoseRequest` suggests hand areas. Tap anything
that isn't fish to drop it, tap again to bring it back. If Vision can't run
(simulator), a color based fallback takes over.

**Keypoints.** PCA finds the long axis. The end with a narrow peduncle followed
by a wide fin is the tail. Nose, fork, back, belly, and eye get placed
automatically and every dot is draggable.

**Fitting.** Each species ships one half template with fins modeled in. The
fitter stretches each cross section to the measured outline, moves fins with
the back and belly, mirrors the side, and scales to real length.

**Coloring.** The photo is projected onto the mesh and each face gets the
average color under it, then snapped to a small palette for that game asset
look.

## Reasons to open it on the water

- **Your Tank.** Every fish you log swims around a low poly aquarium at its real relative size, tail wagging. Tap one to see its stats and watch it do a barrel roll. Feed them once a day or they'll let you know they're hungry.
- **Bite Forecast.** It's fully offline. It scores the next few hours from the moon phase and how close you are to sunrise or sunset at the spot you last logged a fish. It also tells you when the next prime window opens.
- **Daily Quests.** You get three small goals a day, the same on every device. They pay bonus XP when your catch completes them.
- **Streaks.** Log a fish on back to back days to keep your flame lit.

## Dropping in real templates

The placeholder meshes are generated in code (`ProceduralTemplates`). To use a
model from Blender, add `template_<species>.obj` or `template_<species>.usdz` to
the app target, for example `template_largemouthBass.usdz`. It takes over
automatically. Model it like this:

- Nose at x = 0, tail fork at x = 1, tail tips past 1, y up.
- One side only (z >= 0). Put median fins just off z = 0.
- Name objects or groups `body`, `dorsal`, `adipose`, `anal`, `tail`,
  `pectoral`, `pelvic`.
- Aim for 150 to 400 triangles on the half, so 300 to 800 once mirrored.

## Weight estimates

Weight comes from published standard weight equations,
`log10(W g) = a + b * log10(TL mm)`:

| Species | a | b | Source |
| --- | --- | --- | --- |
| Largemouth bass | -5.528 | 3.273 | Henson 1991 |
| Northern pike | -5.437 | 3.096 | Willis 1989 |
| Walleye | -5.453 | 3.180 | Murphy et al. 1990 |
| Rainbow trout | -5.023 | 3.024 | Simpkins and Hubert 1996 |

It's an estimate for an average fish of that length. Your fat prespawn
female will beat it.

## Copy rules

All in-app text lives in `PolyCatchCore/Copy.swift`, and `CopyLintTests` fails
the build's tests if anything sneaks in an em dash, an emoji, or a banned word.

## Sample photos

`scripts/make_samples.py` draws the stand-in sample fish. Drop real photos named
`sample_<species>.jpg` into `PolyCatch/SampleFish` to test with the real thing.
