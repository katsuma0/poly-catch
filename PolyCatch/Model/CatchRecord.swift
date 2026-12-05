import Foundation
import SwiftData
import PolyCatchCore

/// One logged catch. Big blobs (photo, mesh, thumbnail) live in external storage.
@Model
final class CatchRecord {
    var id: UUID
    var caughtAt: Date
    var speciesRaw: String
    /// Total length in meters.
    var lengthMeters: Double
    /// "lidar" or "manual".
    var lengthSource: String
    var estimatedWeightKg: Double
    var latitude: Double?
    var longitude: Double?
    var lure: String
    var weather: String
    var notes: String
    @Attribute(.externalStorage) var photoData: Data?
    @Attribute(.externalStorage) var meshData: Data?
    @Attribute(.externalStorage) var thumbnailData: Data?

    init(
        caughtAt: Date = .now,
        species: Species,
        lengthMeters: Double,
        lengthSource: String = "manual",
        latitude: Double? = nil,
        longitude: Double? = nil,
        lure: String = "",
        weather: String = "",
        notes: String = "",
        photoData: Data? = nil,
        meshData: Data? = nil,
        thumbnailData: Data? = nil
    ) {
        self.id = UUID()
        self.caughtAt = caughtAt
        self.speciesRaw = species.rawValue
        self.lengthMeters = lengthMeters
        self.lengthSource = lengthSource
        self.estimatedWeightKg = WeightEstimator.estimatedKilograms(species: species, lengthMeters: lengthMeters)
        self.latitude = latitude
        self.longitude = longitude
        self.lure = lure
        self.weather = weather
        self.notes = notes
        self.photoData = photoData
        self.meshData = meshData
        self.thumbnailData = thumbnailData
    }

    var species: Species {
        Species(rawValue: speciesRaw) ?? .largemouthBass
    }

    var mesh: FishMesh? {
        guard let meshData else { return nil }
        return try? FishMesh.decoded(from: meshData)
    }

    var hasLocation: Bool { latitude != nil && longitude != nil }
}

enum ShelfSort: String, CaseIterable, Identifiable {
    case date, species, length

    var id: String { rawValue }

    var title: String {
        switch self {
        case .date: return Copy.sortByDate
        case .species: return Copy.sortBySpecies
        case .length: return Copy.sortByLength
        }
    }

    func sorted(_ records: [CatchRecord]) -> [CatchRecord] {
        switch self {
        case .date:
            return records.sorted { $0.caughtAt > $1.caughtAt }
        case .species:
            return records.sorted {
                $0.species.displayName == $1.species.displayName
                    ? $0.lengthMeters > $1.lengthMeters
                    : $0.species.displayName < $1.species.displayName
            }
        case .length:
            return records.sorted { $0.lengthMeters > $1.lengthMeters }
        }
    }
}
