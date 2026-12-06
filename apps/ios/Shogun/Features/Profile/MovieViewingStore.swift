import Combine
import Foundation

@MainActor final class MovieViewingStore: ObservableObject {
    @Published private(set) var entries: [MovieViewing] = []
    @Published private(set) var loaded = false
    @Published private(set) var isSaving = false
    @Published private(set) var loadFailed = false
    private var loadGeneration = 0
    private let service: any MovieViewingServicing

    init(service: any MovieViewingServicing) {
        self.service = service
    }

    func reload() async {
        loadGeneration += 1
        let generation = loadGeneration
        do {
            let updated = try await service.load()
            try Task.checkCancellation()
            guard generation == loadGeneration else { return }
            entries = updated
            loaded = true
            loadFailed = false
        } catch {
            if !Task.isCancelled, generation == loadGeneration { loadFailed = true }
        }
    }

    func log(_ draft: MovieViewingDraft) async -> Bool {
        await write { try await service.log(draft) }
    }

    func correct(id: UUID, date: Date, rating: Int?) async -> Bool {
        await write { try await service.correct(id: id, date: date, rating: rating) }
    }

    func remove(id: UUID) async -> Bool {
        await write { try await service.remove(id: id) }
    }

    private func write(_ operation: () async throws -> Void) async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            try await operation()
            await reload()
            return true
        } catch {
            return false
        }
    }
}
