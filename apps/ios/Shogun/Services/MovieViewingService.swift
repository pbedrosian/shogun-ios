import Foundation

struct MovieViewing: Identifiable {
    let id: UUID
    let movie: Movie
    let viewedOn: String
    let rating: Int?

    var date: Date? { Self.dayFormatter.date(from: viewedOn) }

    static func day(for date: Date) -> String { dayFormatter.string(from: date) }

    private static var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
}

enum ViewingMovie {
    case library(Movie)
    case catalog(CatalogMovie)

    var title: String {
        switch self {
        case .library(let movie): movie.title
        case .catalog(let movie): movie.title
        }
    }
}

struct MovieViewingDraft {
    let id: UUID
    let movie: ViewingMovie
    let date: Date
    let rating: Int?
}

@MainActor protocol MovieViewingServicing {
    func load() async throws -> [MovieViewing]
    func log(_ draft: MovieViewingDraft) async throws
    func correct(id: UUID, date: Date, rating: Int?) async throws
    func remove(id: UUID) async throws
}

@MainActor struct MovieViewingService: MovieViewingServicing {
    private let rpc: SupabaseCollectionService.RPC
    private let catalog: MovieDiscoveryService.Request

    init(backend: AuthenticatedBackendClient) {
        self.init(
            rpc: { try await backend.rpc($0, body: $1) },
            catalog: { try await backend.function("catalog", body: $0) })
    }

    init(rpc: @escaping SupabaseCollectionService.RPC, catalog: @escaping MovieDiscoveryService.Request) {
        self.rpc = rpc
        self.catalog = catalog
    }

    func load() async throws -> [MovieViewing] {
        struct Entry: Decodable {
            let id: UUID
            let movie: BackendMoviePayload
            let viewedOn: String
            let rating: Int?
        }

        let response = try await rpc("movie_viewing_timeline", Data("{}".utf8))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode([Entry].self, from: response).map {
            MovieViewing(id: $0.id, movie: $0.movie.movie, viewedOn: $0.viewedOn, rating: $0.rating)
        }
    }

    func log(_ draft: MovieViewingDraft) async throws {
        let day = MovieViewing.day(for: draft.date)
        let stars: Any = draft.rating as Any? ?? NSNull()
        switch draft.movie {
        case .library(let movie):
            let body = try JSONSerialization.data(withJSONObject: [
                "viewing_id": draft.id.uuidString, "target_movie": movie.id, "day": day, "stars": stars,
            ])
            _ = try await rpc("log_movie_viewing", body)
        case .catalog(let movie):
            let body = try JSONSerialization.data(withJSONObject: [
                "operation": "log_viewing", "requestID": draft.id.uuidString,
                "movieID": movie.id, "day": day, "rating": stars,
            ])
            _ = try await catalog(body)
        }
    }

    func correct(id: UUID, date: Date, rating: Int?) async throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "viewing_id": id.uuidString, "day": MovieViewing.day(for: date),
            "stars": rating as Any? ?? NSNull(),
        ])
        _ = try await rpc("correct_movie_viewing", body)
    }

    func remove(id: UUID) async throws {
        let body = try JSONEncoder().encode(["viewing_id": id.uuidString])
        _ = try await rpc("remove_movie_viewing", body)
    }
}
