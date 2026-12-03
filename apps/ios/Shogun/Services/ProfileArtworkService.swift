import Foundation

enum ProfileArtworkSlot: String, CaseIterable, Hashable, Sendable {
    case photo, banner
}

struct ProfileArtwork: Codable, Equatable {
    var photo: Data?
    var banner: Data?

    subscript(slot: ProfileArtworkSlot) -> Data? {
        get { slot == .photo ? photo : banner }
        set {
            switch slot {
            case .photo: photo = newValue
            case .banner: banner = newValue
            }
        }
    }
}

@MainActor struct ProfileArtworkService {
    let backend: AuthenticatedBackendClient
    let userID: UUID

    func load() async throws -> ProfileArtwork {
        let response = try await backend.rpc("get_profile_artwork", body: Data("{}".utf8))
        return try JSONDecoder().decode(ProfileArtwork.self, from: response)
    }

    func save(_ artwork: ProfileArtwork, changed: Set<ProfileArtworkSlot>) async throws
        -> ProfileArtwork
    {
        let changes = Dictionary(uniqueKeysWithValues: changed.map { ($0.rawValue, artwork[$0]) })
        let payload = try JSONEncoder().encode(["changes": changes])
        let response = try await backend.rpc("save_profile_artwork", body: payload)
        return try JSONDecoder().decode(ProfileArtwork.self, from: response)
    }
}

struct ProfileDetails: Equatable {
    var displayName = ""
    var artwork = ProfileArtwork()

    var name: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Shogun account" : trimmed
    }
}

extension ProfileArtworkService {
    private struct Name: Codable {
        let displayName: String
        enum CodingKeys: String, CodingKey { case displayName = "display_name" }
    }

    private var profilePath: String {
        "rest/v1/profiles?select=display_name&id=eq.\(userID.uuidString)"
    }

    func loadDetails() async throws -> ProfileDetails {
        let data = try await backend.request(path: profilePath, method: "GET")
        guard let profile = try JSONDecoder().decode([Name].self, from: data).first else {
            throw SignInFailure.unavailable
        }
        return ProfileDetails(displayName: profile.displayName, artwork: try await load())
    }

    func saveName(_ displayName: String) async throws {
        let body = try JSONEncoder().encode(Name(displayName: displayName))
        // The account-bound token and profile RLS enforce ownership.
        _ = try await backend.request(path: profilePath, method: "PATCH", body: body)
    }
}
