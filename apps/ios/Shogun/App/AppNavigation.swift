import SwiftUI

enum ShogunTab: Hashable {
    case library, search, profile
}

struct AccountServices {
    var usernameSetup: UsernameSetupService? = nil
    let collection: any CollectionServicing
    let discovery: any MovieDiscoveryServicing
    var profileArtwork: ProfileArtworkService? = nil
    let viewings: any MovieViewingServicing
    var libraryPreferences: UserDefaults? = .standard
}

struct AuthRootView: View {
    let services: ((UUID) -> AccountServices)?
    @EnvironmentObject private var auth: AuthStore
    var body: some View {
        Group {
            #if DEBUG
                if auth.isDemo { DemoTabs().id("offline-demo") } else { accountContent }
            #else
                accountContent
            #endif
        }
        .tint(ShogunTheme.accent)
        .foregroundStyle(ShogunTheme.ink)
        .task { auth.start() }
        .onOpenURL { auth.handle($0) }
    }
    @ViewBuilder private var accountContent: some View {
        if auth.isRestoring {
            ShogunLoadingView("Restoring your session…")
                .frame(maxWidth: .infinity, maxHeight: .infinity).shogunCanvas()
        } else if auth.needsPasswordUpdate {
            PasswordUpdateView()
        } else if let account = auth.account {
            if let service = services?(account.id) {
                if let setup = service.usernameSetup {
                    UsernameSetupGate(service: setup) {
                        ConnectedCollectionTabs(account: account, services: service)
                    }
                    .id(account.id)
                } else {
                    ConnectedCollectionTabs(account: account, services: service).id(account.id)
                }
            } else {
                VStack {
                    ContentUnavailableView(
                        "Collection connection unavailable", systemImage: "wifi.exclamationmark")
                    Button("Sign out", action: auth.signOut)
                }
            }
        } else {
            AuthFormView()
        }
    }
}

#if DEBUG
    private struct DemoTabs: View {
        @StateObject private var catalog = MockCatalog.demoStore()
        @State private var selectedTab: ShogunTab = .library
        @State private var libraryNavigationID = UUID()
        var body: some View {
            TabView(selection: $selectedTab) {
                LibraryView().id(libraryNavigationID)
                    .tabItem { Label("Library", systemImage: "square.grid.2x2") }.tag(
                        ShogunTab.library)
                FixtureSearchView().tabItem { Label("Search", systemImage: "magnifyingglass") }.tag(
                    ShogunTab.search)
                ProfileView { libraryID in
                    guard catalog.libraries.contains(where: { $0.id == libraryID }) else { return }
                    catalog.selectedLibraryID = libraryID
                    catalog.libraryQuery = ""
                    libraryNavigationID = UUID()
                    selectedTab = .library
                }.tabItem { Label("Profile", systemImage: "person.crop.circle") }.tag(
                    ShogunTab.profile)
            }.environmentObject(catalog)
        }
    }

#endif
