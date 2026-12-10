import SwiftUI
import UIKit
import Vision

/// A saved player: name, color, profile picture and face prints used to recognize them in frame.
/// Profiles are opt-in and stay on this iPhone (Application Support), never uploaded.
struct Profile: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var colorIndex: Int
    /// JPEG of the profile picture.
    var photo: Data
    /// Archived Vision feature prints of the face, newest last (a few angles and lighting conditions).
    var prints: [Data]
    var created: Date

    var image: CGImage? { UIImage(data: photo)?.cgImage }
    var color: Color { PlayerPalette.color(colorIndex) }
}

final class ProfileStore: ObservableObject {
    static let shared = ProfileStore()

    @Published private(set) var profiles: [Profile] = []

    /// How alike a player's face prints must be to a profile's (feature-print distance) to count as a match.
    /// Matching is a best overall pairing between the people in frame and the saved profiles, so this
    /// only rules out clear strangers. Tune on device: lower is stricter.
    static let matchThreshold: Float = 0.75
    private static let maxPrints = 8

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profiles.json")
    }()

    private init() {
        if let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([Profile].self, from: data) {
            profiles = list
        }
    }

    /// Unarchived prints per profile, so matching doesn't decode the same data every frame.
    private var cache: [UUID: [VNFeaturePrintObservation]] = [:]

    private func observations(_ p: Profile) -> [VNFeaturePrintObservation] {
        if let c = cache[p.id], c.count == p.prints.count { return c }
        let obs = p.prints.compactMap(VisionJobs.unarchivePrint)
        cache[p.id] = obs
        return obs
    }

    /// How unlike a profile a set of face prints is: for each print, the distance to the profile's closest
    /// print, then the median. Nil if nothing can be compared.
    func cost(_ prints: [VNFeaturePrintObservation], to profile: Profile) -> Float? {
        let refs = observations(profile)
        guard !refs.isEmpty, !prints.isEmpty else { return nil }
        var ds: [Float] = []
        for x in prints {
            var best = Float.greatestFiniteMagnitude
            for y in refs {
                var d: Float = 0
                if (try? x.computeDistance(&d, to: y)) != nil { best = min(best, d) }
            }
            if best < .greatestFiniteMagnitude { ds.append(best) }
        }
        guard !ds.isEmpty else { return nil }
        ds.sort()
        return ds[ds.count / 2]
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    @discardableResult
    func add(name: String, photo: CGImage, prints: [Data]) -> Profile {
        let jpeg = UIImage(cgImage: photo).jpegData(compressionQuality: 0.85) ?? Data()
        let used = Set(profiles.map(\.colorIndex))
        let color = (0..<PlayerPalette.colors.count).first { !used.contains($0) } ?? profiles.count % PlayerPalette.colors.count
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = Profile(id: UUID(), name: trimmed.isEmpty ? "Player \(profiles.count + 1)" : String(trimmed.prefix(14)),
                        colorIndex: color, photo: jpeg, prints: Array(prints.suffix(Self.maxPrints)), created: Date())
        profiles.append(p)
        save()
        return p
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        profiles[i].name = String(trimmed.prefix(14))
        save()
    }

    func updatePhoto(_ id: UUID, photo: CGImage, print: Data?) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].photo = UIImage(cgImage: photo).jpegData(compressionQuality: 0.85) ?? profiles[i].photo
        if let print { learn(id, print: print) } else { save() }
    }

    func delete(_ ids: Set<UUID>) {
        profiles.removeAll { ids.contains($0.id) }
        save()
    }

    func deleteAll() {
        profiles = []
        try? FileManager.default.removeItem(at: url)
    }

    /// Adds a fresh print so recognition keeps up with new haircuts, glasses and lighting.
    func learn(_ id: UUID, print: Data) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].prints.append(print)
        if profiles[i].prints.count > Self.maxPrints { profiles[i].prints.removeFirst(profiles[i].prints.count - Self.maxPrints) }
        save()
    }

    struct Match {
        let profile: Profile
        let distance: Float
    }

    /// The saved profile this face belongs to, if any is a clear match.
    /// `excluding` skips profiles already given to other players in this match.
    func match(print: Data, excluding: Set<UUID> = []) -> Match? {
        var scored: [(Profile, Float)] = []
        for p in profiles where !excluding.contains(p.id) {
            let ds = p.prints.compactMap { VisionJobs.distance(print, $0) }.sorted()
            guard let best = ds.first else { continue }
            // Average of the two closest prints is steadier than the single best.
            let d = ds.count >= 2 ? (ds[0] + ds[1]) / 2 : best
            scored.append((p, d))
        }
        scored.sort { $0.1 < $1.1 }
        guard let first = scored.first, first.1 <= Self.matchThreshold else { return nil }
        // Must clearly beat the runner-up, so look-alikes don't swap.
        if scored.count >= 2 && scored[1].1 - first.1 < 0.06 { return nil }
        return Match(profile: first.0, distance: first.1)
    }
}
