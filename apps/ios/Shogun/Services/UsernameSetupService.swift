import Foundation

@MainActor struct UsernameSetupService {
    let backend: AuthenticatedBackendClient

    enum Claim: Decodable {
        case assigned(String)
        case invalid
        case unavailable

        private enum Key: String, CodingKey { case status, username }
        private enum Status: String, Decodable { case assigned, invalid, unavailable }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Key.self)
            switch try values.decode(Status.self, forKey: .status) {
            case .assigned: self = .assigned(try values.decode(String.self, forKey: .username))
            case .invalid: self = .invalid
            case .unavailable: self = .unavailable
            }
        }
    }

    func savedUsername() async throws -> String? {
        struct Profile: Decodable { let username: String? }
        let response = try await backend.rpc("get_profile_username", body: Data("{}".utf8))
        return try JSONDecoder().decode(Profile.self, from: response).username
    }

    func claim(_ requested: String?) async throws -> Claim {
        let body = try JSONEncoder().encode(["requested": requested])
        let response = try await backend.rpc("claim_profile_username", body: body)
        return try JSONDecoder().decode(Claim.self, from: response)
    }
}
