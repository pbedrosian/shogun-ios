import SwiftUI

enum ViewingEditorSheet {
    case add
    case edit(MovieViewing)

    var entry: MovieViewing? {
        if case .edit(let entry) = self { return entry }
        return nil
    }
}

struct LogMovieViewingView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var search: CatalogSearchStore
    @ObservedObject var viewings: MovieViewingStore
    let libraryMovies: [Movie]
    let editing: MovieViewing?
    let onSaved: @MainActor () async -> Void
    @State private var selectedMovie: ViewingMovie?
    @State private var viewingDate = Date()
    @State private var rating: Int?
    @State private var requestID = UUID()
    @State private var saveFailed = false
    @State private var confirmingRemoval = false

    init(
        discovery: any MovieDiscoveryServicing, viewings: MovieViewingStore,
        libraryMovies: [Movie], editing: MovieViewing? = nil, onSaved: @escaping @MainActor () async -> Void
    ) {
        _search = StateObject(wrappedValue: CatalogSearchStore(service: discovery))
        self.viewings = viewings
        self.libraryMovies = libraryMovies
        self.editing = editing
        if let editing {
            _selectedMovie = State(initialValue: .library(editing.movie))
            _viewingDate = State(initialValue: editing.date ?? Date())
            _rating = State(initialValue: editing.rating)
        }
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            Group {
                if let selectedMovie {
                    viewingForm(selectedMovie)
                } else {
                    ViewingMovieSearch(search: search, libraryMovies: libraryMovies) {
                        selectedMovie = $0
                    }
                }
            }
            .shogunListCanvas()
            .navigationTitle(editing == nil ? "Log a viewing" : "Edit viewing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selectedMovie == nil {
                    if #available(iOS 26.0, *) {
                        ToolbarItem(placement: .cancellationAction) { closeSearchButton }
                            .sharedBackgroundVisibility(.hidden)
                    } else {
                        ToolbarItem(placement: .cancellationAction) { closeSearchButton }
                    }
                } else {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(viewings.isSaving)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let selectedMovie {
                        Button("Save") { save(selectedMovie) }.disabled(viewings.isSaving)
                        .accessibilityIdentifier("viewing.save")
                    }
                }
            }
            .interactiveDismissDisabled(viewings.isSaving)
            .confirmationDialog("Delete this viewing?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
                Button("Delete viewing", role: .destructive) { removeViewing() }
            }
            .onChange(of: viewingDate) { _, _ in requestID = UUID() }
            .onChange(of: rating) { _, _ in requestID = UUID() }
        }
    }

    private var closeSearchButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }

    private func viewingForm(_ movie: ViewingMovie) -> some View {
        Form {
            Section("Movie") {
                ViewingMovieSummary(
                    movie: movie, switchMovie: editing == nil ? chooseDifferentMovie : nil)
            }
            Section {
                DatePicker("Viewing date", selection: $viewingDate, in: ...Date(), displayedComponents: .date)
                    .accessibilityIdentifier("viewing.date")
                Picker("Stars for this viewing", selection: $rating) {
                    Text("No rating").tag(nil as Int?)
                    ForEach(1...5, id: \.self) { stars in
                        Text("^[\(stars) star](inflect: true)").tag(Optional(stars))
                    }
                }
                .accessibilityIdentifier("viewing.rating")
            }
            if editing != nil {
                Button("Delete viewing", role: .destructive) { confirmingRemoval = true }
                    .accessibilityIdentifier("viewing.delete")
            }
            if saveFailed {
                Text("Couldn’t save the viewing. Try again.").foregroundStyle(ShogunTheme.error)
            }
        }
        .disabled(viewings.isSaving)
    }

    private func chooseDifferentMovie() {
        requestID = UUID()
        selectedMovie = nil
    }

    private func save(_ movie: ViewingMovie) {
        let draft = MovieViewingDraft(id: requestID, movie: movie, date: viewingDate, rating: rating)
        Task {
            let saved: Bool
            if let editing {
                saved = await viewings.correct(id: editing.id, date: draft.date, rating: draft.rating)
            } else {
                saved = await viewings.log(draft)
            }
            guard saved else {
                saveFailed = true
                return
            }
            await onSaved()
            dismiss()
        }
    }

    private func removeViewing() {
        guard let editing else { return }
        Task {
            if await viewings.remove(id: editing.id) {
                dismiss()
            } else {
                saveFailed = true
            }
        }
    }
}

private struct ViewingMovieSummary: View {
    let movie: ViewingMovie
    let switchMovie: (() -> Void)?

    var body: some View {
        HStack(spacing: ShogunTheme.Spacing.selector) {
            Group {
                switch movie {
                case .library(let movie): PosterView(movie: movie)
                case .catalog(let movie): CatalogPosterView(movie: movie)
                }
            }
            .frame(width: ShogunTheme.Size.searchPosterWidth)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.tight) {
                Text(movie.title)
                    .font(ShogunTheme.Typography.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let switchMovie {
                    Button(action: switchMovie) {
                        Text("Switch movie")
                            .font(ShogunTheme.Typography.footnote)
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, ShogunTheme.Spacing.tight)
    }
}

private struct ViewingMovieSearch: View {
    @ObservedObject var search: CatalogSearchStore
    let libraryMovies: [Movie]
    let select: (ViewingMovie) -> Void

    private var localMatches: [Movie] {
        let query = search.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return libraryMovies.filter { $0.title.localizedStandardContains(query) }
    }

    var body: some View {
        let matches = localMatches
        let localIDs = Set(matches.compactMap(\.tmdbID))
        List {
            Group {
                if search.phase == .loading, matches.isEmpty {
                    ShogunInlineProgressView("Searching movies…")
                }
                ForEach(matches) { movie in
                    Button { select(.library(movie)) } label: {
                        MovieResultRow(
                            title: movie.title, year: movie.releaseYearText,
                            isOwned: true, artwork: PosterView(movie: movie))
                    }
                    .accessibilityIdentifier("viewing.library.\(movie.id)")
                }
                ForEach(search.results.filter { !localIDs.contains($0.id) }) { movie in
                    Button { select(.catalog(movie)) } label: {
                        MovieResultRow(
                            title: movie.title, year: movie.releaseYearText,
                            isOwned: false, artwork: CatalogPosterView(movie: movie))
                    }
                    .accessibilityIdentifier("viewing.result.\(movie.id)")
                }
                if search.phase == .empty, matches.isEmpty { Text("No movies found.") }
                if let error = search.error {
                    Text(error).foregroundStyle(ShogunTheme.error)
                    Button("Retry search", action: search.retry)
                } else if search.canLoadMore {
                    Button("Load more movies", action: search.loadMore)
                }
                if search.phase == .loadingMore {
                    ShogunInlineProgressView("Loading more movies…")
                }
            }
            .listRowBackground(ShogunTheme.surface)
        }
        .searchable(
            text: $search.query, placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search movies"
        )
        .onChange(of: search.query) { _, _ in search.search() }
        .onSubmit(of: .search) { search.search(immediately: true) }
    }
}
