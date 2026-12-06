import Foundation
import XCTest
@testable import Shogun

@MainActor final class MovieViewingServiceTests: XCTestCase {
    func testTimelinePreservesViewingDateAndCanonicalMovieIdentity() async throws {
        let service = MovieViewingService(rpc: { name, _ in
            XCTAssertEqual(name, "movie_viewing_timeline")
            return Data("""
                [{"id":"40000000-0000-0000-0000-000000000001","viewed_on":"2026-12-04","rating":4,
                  "movie":{"id":"movie-id","title":"Arrival","release_year":2016,"synopsis":"",
                           "tmdb_id":329865}}]
                """.utf8)
        }, catalog: { _ in Data() })
        let entries = try await service.load()
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry.movie.id, "movie-id")
        XCTAssertEqual(entry.movie.tmdbID, 329865)
        XCTAssertEqual(entry.rating, 4)
        XCTAssertEqual(MovieViewing.day(for: try XCTUnwrap(entry.date)), "2026-12-04")
    }

    func testAuthenticatedWritesSendOnlyViewingIntent() async throws {
        var requests: [(String, [String: Any])] = []
        let service = MovieViewingService(rpc: { name, data in
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            requests.append((name, body))
            return Data()
        }, catalog: { data in
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            requests.append(("catalog", body))
            return Data()
        })
        let id = UUID()
        let date = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 4)))
        let provider = CatalogMovie(id: 329865, title: "Arrival", year: 2016, synopsis: "", posterURL: nil,
                                    runtimeMinutes: nil, genres: [], director: nil)
        try await service.log(.init(id: id, movie: .library(Fixtures.arrival), date: date, rating: nil))
        try await service.log(.init(id: id, movie: .catalog(provider), date: date, rating: 3))
        try await service.correct(id: id, date: date, rating: 4)
        try await service.remove(id: id)
        XCTAssertEqual(requests.map(\.0), ["log_movie_viewing", "catalog", "correct_movie_viewing", "remove_movie_viewing"])
        XCTAssertEqual(requests[0].1["target_movie"] as? String, Fixtures.arrival.id)
        XCTAssertTrue(requests[0].1["stars"] is NSNull)
        XCTAssertEqual(requests[1].1["movieID"] as? Int, 329865)
        XCTAssertEqual(requests[1].1["day"] as? String, "2026-12-04")
        XCTAssertEqual(requests[1].1["rating"] as? Int, 3)
        XCTAssertEqual(requests[2].1["stars"] as? Int, 4)
        XCTAssertEqual(requests[3].1["viewing_id"] as? String, id.uuidString)
        XCTAssertTrue(requests.allSatisfy { $0.1["actor"] == nil && $0.1["libraryID"] == nil })
    }
}
