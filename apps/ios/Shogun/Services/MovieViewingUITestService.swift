#if DEBUG
    import Foundation

    @MainActor final class MovieViewingUITestService: MovieViewingServicing {
        private var entries: [MovieViewing] = []

        func load() async throws -> [MovieViewing] {
            entries.sorted { $0.viewedOn > $1.viewedOn }
        }

        func log(_ draft: MovieViewingDraft) async throws {
            guard !entries.contains(where: { $0.id == draft.id }) else { return }
            let movie: Movie
            switch draft.movie {
            case .library(let selected): movie = selected
            case .catalog(let selected):
                movie = Movie(
                    id: selected.id == DiscoveryUITestService.arrival.id
                        ? CollectionUITestService.sampleMovieID : String(selected.id),
                    title: selected.title, year: selected.year,
                    palette: 0, synopsis: selected.synopsis, tmdbID: selected.id,
                    director: selected.director, runtimeMinutes: selected.runtimeMinutes,
                    genres: selected.genres, posterURL: selected.posterURL)
            }
            entries.insert(
                MovieViewing(id: draft.id, movie: movie, viewedOn: MovieViewing.day(for: draft.date), rating: draft.rating),
                at: 0)
        }

        func correct(id: UUID, date: Date, rating: Int?) async throws {
            guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
            entries[index] = MovieViewing(
                id: id, movie: entries[index].movie,
                viewedOn: MovieViewing.day(for: date), rating: rating)
        }

        func remove(id: UUID) async throws { entries.removeAll { $0.id == id } }
    }
#endif
