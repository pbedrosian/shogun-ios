import SwiftUI

struct ProfileWatchedSection: View {
    @Environment(\.movieDiscovery) private var discovery
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject var collection: CollectionStore
    @ObservedObject var viewings: MovieViewingStore
    @AppStorage("profile.watched.grid") private var showsGrid = false
    let present: (ViewingEditorSheet) -> Void
    let openMovie: (Movie) -> Void
    let showActions: (MovieViewing, Movie) -> Void

    var body: some View {
        let moviesByID = Dictionary(uniqueKeysWithValues: (collection.catalog?.movies ?? []).map { ($0.id, $0) })
        Section {
            if viewings.loadFailed {
                Text("Couldn’t load your viewings.").foregroundStyle(ShogunTheme.error)
                Button("Retry") { Task { await viewings.reload() } }
            }
            if viewings.entries.isEmpty {
                if viewings.loaded {
                    Text("No viewings logged yet")
                        .foregroundStyle(ShogunTheme.muted)
                } else if !viewings.loadFailed {
                    ProgressView("Loading viewings…")
                }
            } else if showsGrid {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: ShogunTheme.Spacing.control, alignment: .top),
                        count: typeSize.isAccessibilitySize ? 1 : 3),
                    spacing: ShogunTheme.Spacing.regular
                ) {
                    ForEach(viewings.entries) { entry in
                        entryLink(entry, movie: moviesByID[entry.movie.id] ?? entry.movie, grid: true)
                    }
                }
            } else {
                ForEach(viewings.entries) { entry in
                    entryLink(entry, movie: moviesByID[entry.movie.id] ?? entry.movie, grid: false)
                }
            }
        } header: {
            HStack {
                Text("Timeline")
                Spacer()
                Button {
                    showsGrid.toggle()
                } label: {
                    Image(systemName: showsGrid ? "list.bullet" : "square.grid.2x2")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(showsGrid ? "Show as list" : "Show as grid")
                .accessibilityIdentifier("viewing.toggleLayout")
                Button { present(.add) } label: {
                    Image(systemName: "plus")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Log a viewing")
                .accessibilityIdentifier("viewing.add")
                .disabled(discovery == nil)
            }
        }
        .listRowInsets(
            EdgeInsets(top: ShogunTheme.Spacing.small, leading: 0,
                       bottom: ShogunTheme.Spacing.control, trailing: 0))
        .listRowBackground(Color.clear)
        .task {
            if !viewings.loaded { await viewings.reload() }
        }
        if let catalog = collection.catalog {
            LegacyWatchedSection(catalog: catalog, loggedMovieIDs: Set(viewings.entries.map(\.movie.id)))
                .listRowInsets(
                    EdgeInsets(top: ShogunTheme.Spacing.control, leading: 0,
                               bottom: ShogunTheme.Spacing.control, trailing: 0))
                .listRowBackground(Color.clear)
        }
    }

    private func entryLink(_ entry: MovieViewing, movie: Movie, grid: Bool) -> some View {
        Button { openMovie(movie) } label: {
            entryLabel(entry, movie: movie, grid: grid)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("viewing.entry")
        .accessibilityAction(named: "Viewing actions") { showActions(entry, movie) }
        .simultaneousGesture(LongPressGesture().onEnded { _ in showActions(entry, movie) })
    }

    private func entryLabel(_ entry: MovieViewing, movie: Movie, grid: Bool) -> some View {
        let layout = grid
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: ShogunTheme.Spacing.small))
            : AnyLayout(HStackLayout(alignment: .center, spacing: ShogunTheme.Spacing.control))
        return layout {
            PosterView(movie: movie)
                .frame(maxWidth: grid ? .infinity : 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.tight) {
                Text(movie.title).font(ShogunTheme.Typography.emphasizedBody)
                    .foregroundStyle(ShogunTheme.ink)
                ViewingDateAndRating(entry: entry)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct WatchedViewingActionsSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let movie: Movie
    let canChangeCover: Bool
    let edit: () -> Void
    let changeCover: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.control) {
                HStack(spacing: ShogunTheme.Spacing.control) {
                    PosterView(movie: movie)
                        .frame(width: 46)
                        .accessibilityHidden(true)
                    Text(movie.title)
                        .font(ShogunTheme.Typography.headline)
                        .foregroundStyle(ShogunTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("viewing.actions.title")
                }
                Divider()
                actionRow("Edit Viewing", icon: "pencil", action: edit)
                actionRow("Change cover", icon: "photo", action: changeCover)
                    .disabled(!canChangeCover)
            }
            .padding(ShogunTheme.Spacing.screen)
        }
        .padding(.top, ShogunTheme.Spacing.control)
        .shogunCanvas()
        .presentationDetents(typeSize.isAccessibilitySize ? [.medium, .large] : [.height(230), .medium])
        .presentationDragIndicator(.visible)
    }

    private func actionRow(_ title: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(ShogunTheme.Typography.body)
                .frame(minHeight: ShogunTheme.Size.touchTarget)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct WatchedMovieDetail: View {
    let movie: Movie
    let catalog: CatalogStore?

    var body: some View {
        if let catalog {
            MovieDetailView(movie: movie)
                .environmentObject(catalog)
                .toolbar(.visible, for: .navigationBar)
        } else {
            ScrollView {
                MovieDetailOverview(movie: movie)
                    .padding(ShogunTheme.Spacing.screen)
            }
            .shogunCanvas()
            .navigationTitle(movie.title)
            .toolbar(.visible, for: .navigationBar)
        }
    }
}

private struct LegacyWatchedSection: View {
    @ObservedObject var catalog: CatalogStore
    let loggedMovieIDs: Set<String>

    var body: some View {
        let movies = catalog.watchedMovies.filter { !loggedMovieIDs.contains($0.id) }
        if !movies.isEmpty {
            Section("Watched without a date") {
                ForEach(movies) { movie in
                    NavigationLink {
                        MovieDetailView(movie: movie)
                            .environmentObject(catalog)
                            .toolbar(.visible, for: .navigationBar)
                    } label: {
                        Label(movie.title, systemImage: "film")
                    }
                    .accessibilityIdentifier("profile.watched.\(movie.id)")
                }
            }
        }
    }
}

struct ViewingDateAndRating: View {
    let entry: MovieViewing

    var body: some View {
        VStack(alignment: .leading, spacing: ShogunTheme.Spacing.tight) {
            if let date = entry.date {
                Text(date, format: .dateTime.month(.abbreviated).day().year())
            }
            if let rating = entry.rating {
                Label("\(rating) of 5 stars", systemImage: "star.fill")
            }
        }
        .font(ShogunTheme.Typography.caption)
        .foregroundStyle(ShogunTheme.muted)
    }
}

struct MovieViewingHistory: View {
    @ObservedObject var viewings: MovieViewingStore
    let movieID: String

    var body: some View {
        let entries = viewings.entries.filter { $0.movie.id == movieID }
        if !entries.isEmpty {
            GroupBox {
                VStack(alignment: .leading, spacing: ShogunTheme.Spacing.control) {
                    ForEach(entries) { entry in
                        ViewingDateAndRating(entry: entry)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Text("Watch history")
                    .font(ShogunTheme.Typography.headline)
            }
        }
        Color.clear.frame(height: 0).accessibilityHidden(true)
            .task {
                if !viewings.loaded { await viewings.reload() }
            }
    }
}
