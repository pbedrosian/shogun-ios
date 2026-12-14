import SwiftUI

struct AccountProfileView: View {
    let account: AuthAccount
    let profileArtwork: ProfileArtworkService?
    let collectionItemCount: Int?
    let openLibrary: (String) -> Void
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.collection) private var collection
    @Environment(\.movieViewings) private var viewings
    @Environment(\.movieDiscovery) private var discovery
    private enum Sheet: Identifiable {
        case delete, artwork, viewing(ViewingEditorSheet), viewingCover(Movie)
        case viewingActions(MovieViewing, Movie)

        var id: String {
            switch self {
            case .delete: "delete"
            case .artwork: "artwork"
            case .viewingActions(let entry, _): "viewing-actions-\(entry.id)"
            case .viewingCover(let movie): "cover-\(movie.id)"
            case .viewing(let editor): editor.entry?.id.uuidString ?? "log-viewing"
            }
        }
    }

    private enum ProfileSection: String {
        case watched = "Watched"
        case more = "More"
    }

    @State private var selectedWatchedMovie: Movie?
    @State private var selectedSection = ProfileSection.watched
    @StateObject private var images = ProfileArtworkPresentation()
    @State private var presentedSheet: Sheet?
    @State private var nextSheet: Sheet?
    @State private var connectingApple = false
    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        if let profileArtwork {
                            EditableProfileHeader(
                                profile: images.profile, collectionItemCount: collectionItemCount,
                                canEdit: images.loaded,
                                edit: { presentedSheet = .artwork }, loadFailed: images.loadFailed
                            ) { Task { await images.load(using: profileArtwork) } }
                            .listRowInsets(EdgeInsets())
                        } else {
                            ProfileHeader(
                                name: "Shogun account", email: account.email, badge: nil)
                        }
                    }.listRowBackground(ShogunTheme.canvas)
                    Section {
                        Picker("Profile section", selection: $selectedSection) {
                            Text(ProfileSection.watched.rawValue).tag(ProfileSection.watched)
                            Text(ProfileSection.more.rawValue).tag(ProfileSection.more)
                        }
                        .pickerStyle(.segmented)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                    switch selectedSection {
                    case .watched:
                        if let collection, let viewings {
                            ProfileWatchedSection(collection: collection, viewings: viewings) {
                                presentedSheet = .viewing($0)
                            } openMovie: {
                                if presentedSheet == nil { selectedWatchedMovie = $0 }
                            } showActions: { entry, movie in
                                presentedSheet = .viewingActions(entry, movie)
                            }
                        }
                    case .more:
                        moreSections
                    }

                }.listRowBackground(ShogunTheme.surface)
            }
            .listSectionSpacing(ShogunTheme.Spacing.control)
            .navigationDestination(item: $selectedWatchedMovie) { movie in
                WatchedMovieDetail(movie: movie, catalog: collection?.catalog)
            }
            .navigationTitle("Profile").navigationBarTitleDisplayMode(.inline)
                .toolbar(profileArtwork == nil ? .visible : .hidden, for: .navigationBar)
                .contentMargins(.top, profileArtwork == nil ? nil : 0, for: .scrollContent)
                .scrollContentBackground(.hidden).background(
                    ShogunTheme.canvas
                )
                .alert("Connect Apple to this Shogun account?", isPresented: $connectingApple) {
                    Button("Continue with Apple", action: auth.linkAppleIdentity)
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(
                        "Add Apple as a sign-in method for \(account.email). You’ll keep your current library and collection. An Apple identity already used by another Shogun account cannot be moved here."
                    )
                }
                .task {
                    if let profileArtwork, !images.loaded {
                        await images.load(using: profileArtwork)
                    }
                }
                .sheet(item: $presentedSheet, onDismiss: {
                    if let queued = nextSheet {
                        nextSheet = nil
                        presentedSheet = queued
                    }
                }) { sheet in
                    switch sheet {
                    case .delete: DeleteAccountView()
                    case .artwork:
                        if let profileArtwork {
                            ProfileArtworkEditor(profile: images.profile, service: profileArtwork) {
                                images.profile = $0
                            }
                        }
                    case .viewing(let editor):
                        viewingEditor(editor)
                    case .viewingActions(let entry, let movie):
                        WatchedViewingActionsSheet(
                            movie: movie,
                            canChangeCover: movie.tmdbID != nil && collection?.catalog != nil
                        ) {
                            followViewingAction(with: .viewing(.edit(entry)))
                        } changeCover: {
                            followViewingAction(with: .viewingCover(movie))
                        }
                    case .viewingCover(let movie):
                        if let collection, let tmdbID = movie.tmdbID {
                            MovieCoverPicker(movie: movie, tmdbID: tmdbID, collection: collection)
                        }
                    }
                }
        }
    }

    private func followViewingAction(with sheet: Sheet) {
        nextSheet = sheet
        presentedSheet = nil
    }

    @ViewBuilder private func viewingEditor(_ editor: ViewingEditorSheet) -> some View {
        if let collection, let viewings, let discovery {
            let catalog = collection.catalog
            let ownedIDs = Set(catalog?.copies.map(\.movieID) ?? [])
            LogMovieViewingView(
                discovery: discovery, viewings: viewings,
                libraryMovies: catalog?.movies.filter { ownedIDs.contains($0.id) } ?? [],
                editing: editor.entry,
                defaultRating: { movie in
                    guard let catalog = collection.catalog else { return nil }
                    let stored: Movie?
                    switch movie {
                    case .library(let movie): stored = movie
                    case .catalog(let movie):
                        stored = catalog.movies.first { $0.tmdbID == movie.id }
                    }
                    return stored.flatMap { catalog.state(for: $0).rating }
                }
            ) {
                await collection.refresh()
            }
        }
    }

    @ViewBuilder private var moreSections: some View {
        if let collection {
            CollectionProfileSection(store: collection, openLibrary: openLibrary)
        } else {
            Section("Your personal library") {
                Label(account.libraryName, systemImage: "person").badge("Personal")
            }
        }
        if auth.appleIdentityLinkingAvailable {
            Section("Sign-in methods") {
                if account.appleIdentityLinked {
                    Label("Apple connected", systemImage: "checkmark.circle")
                        .accessibilityIdentifier("auth.appleConnected")
                } else {
                    Button("Connect Apple account") {
                        auth.clearFeedback()
                        connectingApple = true
                    }
                    .disabled(auth.isBusy)
                    .accessibilityIdentifier("auth.connectApple")
                }
                if auth.isBusy { ProgressView("Connecting Apple…") }
                if let message = auth.message { Text(message) }
            }
        }
        Section {
            NavigationLink("About & credits") { ShogunAboutView() }
        }
        Section {
            if let error = auth.error {
                Text(error).foregroundStyle(ShogunTheme.error).accessibilityIdentifier(
                    "auth.error")
            }
            Button("Sign out", role: .destructive, action: auth.signOut).disabled(
                auth.isBusy
            ).accessibilityIdentifier("auth.signOut")
        } footer: {
            HStack {
                Spacer()
                Button("Delete account", role: .destructive) {
                    auth.clearFeedback()
                    presentedSheet = .delete
                }
                .buttonStyle(.plain)
                .font(ShogunTheme.Typography.footnote)
                .foregroundStyle(ShogunTheme.muted)
                .frame(minHeight: ShogunTheme.Size.touchTarget)
                .disabled(auth.isBusy).accessibilityIdentifier("auth.deleteAccount")
                Spacer()
            }
            .textCase(nil)
        }
    }
}

private struct CollectionProfileSection: View {
    @ObservedObject var store: CollectionStore
    let openLibrary: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private var libraries: [MovieLibrary] {
        let all = store.catalog?.libraries ?? []
        return all.filter { $0.id == store.defaultLibraryID }
            + all.filter { $0.id != store.defaultLibraryID }
    }
    var body: some View {
        Section {
            ForEach(Array(libraries.prefix(3))) { library in
                Button {
                    openLibrary(library.id)
                } label: {
                    LibraryProfileRow(
                        library: library, isDefault: library.id == store.defaultLibraryID)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Open this library")
                .accessibilityIdentifier("profile.openLibrary.\(library.id)")
            }
            if libraries.isEmpty {
                Text("No libraries yet").foregroundStyle(ShogunTheme.muted)
            }
            if libraries.count > 3 {
                NavigationLink("See all libraries") { LibraryPreferencesView(store: store) }
            }
        } header: {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: ShogunTheme.Spacing.small) {
                    Text("Libraries")
                    manageLink
                }
            } else {
                HStack {
                    Text("Libraries")
                    Spacer()
                    manageLink
                }
            }
        }
    }
    private var manageLink: some View {
        NavigationLink("Manage") { LibraryPreferencesView(store: store) }
            .frame(minHeight: ShogunTheme.Size.touchTarget)
            .textCase(nil)
            .accessibilityLabel("Manage libraries")
            .accessibilityIdentifier("profile.manageLibraries")
    }
}

private struct LibraryProfileRow: View {
    let library: MovieLibrary
    let isDefault: Bool
    var body: some View {
        HStack(spacing: ShogunTheme.Spacing.control) {
            Image(systemName: library.isShared ? "person.2.fill" : "film.stack.fill")
                .font(ShogunTheme.Typography.viewIcon)
                .foregroundStyle(ShogunTheme.muted)
                .frame(width: ShogunTheme.Size.touchTarget, height: ShogunTheme.Size.touchTarget)
                .background(
                    ShogunTheme.raised,
                    in: RoundedRectangle(cornerRadius: ShogunTheme.Radius.poster)
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.tight) {
                Text(library.name).font(ShogunTheme.Typography.emphasizedBody)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text(
                    isDefault
                        ? "Default library"
                        : (library.isShared ? "Shared library" : "Personal library")
                )
                .font(ShogunTheme.Typography.caption).foregroundStyle(ShogunTheme.muted)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LibraryPreferencesView: View {
    @ObservedObject var store: CollectionStore
    @State private var creatingLibrary = false
    var body: some View {
        List {
            Group {
                Section {
                    ForEach(store.catalog?.libraries ?? []) { library in
                        Button {
                            Task { _ = await store.setDefault(libraryID: library.id) }
                        } label: {
                            HStack(spacing: ShogunTheme.Spacing.control) {
                                LibraryProfileRow(
                                    library: library,
                                    isDefault: library.id == store.defaultLibraryID)
                                if library.id == store.defaultLibraryID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(ShogunTheme.accent).accessibilityHidden(
                                            true)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(
                            store.isBusy
                                || store.catalog?.writableLibraries.contains(where: {
                                    $0.id == library.id
                                }) != true
                        )
                        .accessibilityLabel(library.name)
                        .accessibilityValue(
                            library.id == store.defaultLibraryID
                                ? "Default library"
                                : (store.catalog?.writableLibraries.contains(where: {
                                    $0.id == library.id
                                }) == true ? "Select as default" : "Read only")
                        )
                        .accessibilityIdentifier("profile.defaultLibrary.\(library.id)")
                    }
                } header: {
                    Text("Default library")
                } footer: {
                    Text(
                        "Choose the library selected when you open your collection. Only libraries you can add movies to can be the default."
                    )
                }
                Section {
                    Button("Create library") { creatingLibrary = true }
                        .disabled(store.isBusy)
                    CollectionFeedback(store: store)
                }
            }.listRowBackground(ShogunTheme.surface)
        }
        .shogunListCanvas()
        .navigationTitle("Manage libraries")
        .shogunBackButton()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $creatingLibrary) { CreateLibrarySheet() }
    }
}

private struct ShogunAboutView: View {
    var body: some View {
        List {
            Group {
                Section("Shogun") {
                    LabeledContent(
                        "Version",
                        value: Bundle.main.object(
                            forInfoDictionaryKey: "ShogunDisplayVersion") as? String
                            ?? Bundle.main.object(
                                forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                            ?? "—")
                }
                Section("Movie information") { TMDBAttributionView() }
            }.listRowBackground(ShogunTheme.surface)
        }
        .shogunListCanvas()
        .navigationTitle("About & credits")
        .shogunBackButton()
        .navigationBarTitleDisplayMode(.inline)
    }
}
