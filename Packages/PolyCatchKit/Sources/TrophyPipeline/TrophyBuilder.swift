import Foundation
import PolyCatchCore
import KeypointStage
import FittingStage
import ColoringStage

/// Everything the pipeline needs once you've confirmed the mask and dots.
public struct TrophyInput: Sendable {
    public var image: RGBAImage
    public var mask: BinaryMask
    public var keypoints: FishKeypoints
    public var species: Species
    public var totalLengthMeters: Double

    public init(image: RGBAImage, mask: BinaryMask, keypoints: FishKeypoints, species: Species, totalLengthMeters: Double) {
        self.image = image
        self.mask = mask
        self.keypoints = keypoints
        self.species = species
        self.totalLengthMeters = totalLengthMeters
    }
}

public struct TrophyBuild: Sendable {
    public var mesh: FishMesh
    public var profile: BodyProfile
    public var forkLengthMeters: Double
}

/// Glues the stages together: profile -> template fit -> coloring.
public enum TrophyBuilder {
    public static func build(_ input: TrophyInput, library: TemplateLibrary = .shared) -> TrophyBuild {
        let profile = ProfileExtractor.profile(mask: input.mask, keypoints: input.keypoints)
        let template = library.template(for: input.species)
        let fit = TemplateFitter.fit(template, to: profile, totalLengthMeters: input.totalLengthMeters)
        let colored = FaceColorSampler.colorize(fit.mesh, forkLengthMeters: fit.forkLengthMeters, image: input.image,
                                                mask: input.mask, keypoints: input.keypoints,
                                                fallback: input.species.fallbackColor)
        return TrophyBuild(mesh: colored, profile: profile, forkLengthMeters: fit.forkLengthMeters)
    }
}
