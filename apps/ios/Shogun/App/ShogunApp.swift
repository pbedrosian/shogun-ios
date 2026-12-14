import SwiftUI

@main struct ShogunApp: App {
    private let services: ((UUID) -> AccountServices)?
    @StateObject private var auth: AuthStore
    init() {
        ShogunSystemAppearance.configure()
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-shogun-demo") {
                services = nil
                _auth = StateObject(wrappedValue: AuthStore(service: nil, demo: true))
                return
            }
            if ProcessInfo.processInfo.arguments.contains("-shogun-auth-ui") {
                let preferences = UserDefaults(
                    suiteName: ProcessInfo.processInfo.environment["SHOGUN_UI_PREFERENCES_SUITE"]
                        ?? "shogun-ui-preferences")
                services = {
                    AccountServices(
                        usernameSetup: UsernameSetupUITestBackend.service(),
                        collection: CollectionUITestService(userID: $0),
                        discovery: DiscoveryUITestService(),
                        profileArtwork: ProfileArtworkUITestBackend.service(for: $0),
                        viewings: MovieViewingUITestService(),
                        libraryPreferences: preferences)
                }
                _auth = StateObject(
                    wrappedValue: AuthStore(
                        service: AuthUITestService(),
                        previewAppleSignIn: ProcessInfo.processInfo.arguments.contains(
                            "-shogun-auth-apple-preview")))
                return
            }
            let allowHTTP = true
        #else
            let allowHTTP = false
        #endif
        let config = try? AuthConfiguration(
            info: Bundle.main.infoDictionary ?? [:], allowLocalHTTP: allowHTTP)
        let appleManagement =
            Bundle.main.object(forInfoDictionaryKey: "ShogunAppleAccountManagementEnabled")
            as? Bool == true
        let appleEnabled =
            Bundle.main.object(forInfoDictionaryKey: "ShogunAppleSignInEnabled") as? Bool == true
        let googleEnabled =
            Bundle.main.object(forInfoDictionaryKey: "ShogunGoogleSignInEnabled") as? Bool == true
        #if DEBUG
            let applePreview = true
        #else
            let applePreview = false
        #endif
        let service = config.map {
            SupabaseAuthService(
                config: $0, appleDeletionAvailable: appleManagement,
                appleIdentityLinkingAvailable: appleManagement,
                appleSignInAvailable: appleEnabled,
                googleSignInAvailable: googleEnabled)
        }
        _auth = StateObject(
            wrappedValue: AuthStore(service: service, previewAppleSignIn: applePreview))
        services = service.map { auth in
            { userID in
                let backend = auth.backendClient(for: userID)
                return AccountServices(
                    usernameSetup: UsernameSetupService(backend: backend),
                    collection: SupabaseCollectionService(
                        catalog: {
                            try await backend.function("catalog", body: $0)
                        }
                    ) { try await backend.rpc($0, body: $1) },
                    discovery: MovieDiscoveryService {
                        try await backend.function("catalog", body: $0)
                    },
                    profileArtwork: ProfileArtworkService(backend: backend, userID: userID),
                    viewings: MovieViewingService(backend: backend))
            }
        }
    }
    private var fixtureAppearance: ColorScheme? {
        #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-shogun-auth-ui") || args.contains("-shogun-demo"),
                let index = args.firstIndex(of: "-AppleInterfaceStyle"), index + 1 < args.count
            {
                return args[index + 1] == "Dark" ? .dark : .light
            }
        #endif
        return nil
    }
    var body: some Scene {
        WindowGroup {
            AuthRootView(services: services).environmentObject(auth).preferredColorScheme(
                fixtureAppearance)
        }
    }
}
