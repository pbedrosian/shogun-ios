import SwiftUI

@MainActor final class UsernameSetupStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case choose
        case confirmed(String)
        case ready(String)
        case loadFailed(LoadFailure)
    }

    enum LoadFailure { case setupUnavailable, connection, unexpected }

    @Published private(set) var phase = Phase.loading
    @Published private(set) var isClaiming = false
    @Published private(set) var error: LocalizedStringKey?
    private let service: UsernameSetupService

    init(service: UsernameSetupService) {
        self.service = service
    }

    func load() async {
        switch phase {
        case .loading, .loadFailed: break
        default: return
        }
        phase = .loading
        do {
            let username = try await service.savedUsername()
            try Task.checkCancellation()
            phase = username.map(Phase.ready) ?? .choose
        } catch {
            guard !Task.isCancelled else { return }
            if let http = error as? BackendHTTPError, http.status == 404 {
                phase = .loadFailed(.setupUnavailable)
            } else if error is URLError {
                phase = .loadFailed(.connection)
            } else {
                phase = .loadFailed(.unexpected)
            }
        }
    }

    func claim(_ value: String?) async {
        guard phase == .choose, !isClaiming else { return }
        isClaiming = true
        error = nil
        defer { isClaiming = false }
        do {
            let claim = try await service.claim(value)
            try Task.checkCancellation()
            switch claim {
            case .assigned(let username): phase = .confirmed(username)
            case .invalid: error = "Use 3–24 letters, numbers, or underscores."
            case .unavailable: error = "That username is taken. Try another."
            }
        } catch {
            if !Task.isCancelled { self.error = "Couldn’t save your username. Try again." }
        }
    }

    func continueToCollection() {
        guard case .confirmed(let username) = phase else { return }
        phase = .ready(username)
    }
}
