import SwiftUI

struct MovieDetailView: View {
    @EnvironmentObject private var store: CatalogStore
    @Environment(\.collection) private var collection
    @Environment(\.movieViewings) private var viewings
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PersonalMovieState?
    @State private var saving = false
    @State private var editingLibrary: MovieLibrary?
    @State private var choosingCover = false
    @State private var showsMovieActions = false
    @State private var nextMovieAction: MovieDetailAction?
    @State private var removal: RemovalIntent?
    @State private var confirmingRemoval = false
    let movie: Movie
    private var currentMovie: Movie { store.movies.first { $0.id == movie.id } ?? movie }
    private var diary: PersonalMovieState { draft ?? store.state(for: movie) }
    private func edit(watched: Bool? = nil, rating: Int? = nil, clearRating: Bool = false) {
        if collection == nil {
            store.update(movie, watched: watched, rating: rating, clearRating: clearRating)
        } else {
            var value = diary
            if let watched { value.watched = watched }
            if clearRating { value.rating = nil } else if let rating { value.rating = rating }
            draft = value
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.large) {
                MovieDetailOverview(movie: currentMovie)
                GroupBox {
                    VStack(alignment: .leading, spacing: ShogunTheme.Spacing.control) {
                        Label("Owned copies", systemImage: "opticaldisc").font(
                            ShogunTheme.Typography.headline)
                        if store.copies(for: movie).isEmpty {
                            Text("Not in your libraries yet.").foregroundStyle(ShogunTheme.muted)
                        }
                        ForEach(store.libraries) { library in
                            let copies = store.copies(for: movie, libraryID: library.id)
                            if !copies.isEmpty {
                                VStack(alignment: .leading, spacing: ShogunTheme.Spacing.tight) {
                                    Text(library.name).font(ShogunTheme.Typography.emphasizedBody)
                                    Text(copies.map { $0.format.rawValue }.joined(separator: " · "))
                                        .font(ShogunTheme.Typography.body).foregroundStyle(
                                            ShogunTheme.muted)
                                    Text("\(copies.count) \(copies.count == 1 ? "copy" : "copies")")
                                        .font(ShogunTheme.Typography.caption).foregroundStyle(
                                            ShogunTheme.muted)
                                }
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: ShogunTheme.Spacing.regular) {
                        Text("Your viewing diary").font(ShogunTheme.Typography.headline)
                        Toggle(
                            "Watched",
                            isOn: Binding(get: { diary.watched }, set: { edit(watched: $0) }))
                        Text("Personal rating").font(ShogunTheme.Typography.body)
                        HStack {
                            ForEach(1...5, id: \.self) { rating in
                                Button {
                                    edit(rating: rating)
                                } label: {
                                    Image(
                                        systemName: rating <= (diary.rating ?? 0)
                                            ? "star.fill" : "star")
                                }.buttonStyle(ShogunRatingButtonStyle()).accessibilityLabel(
                                    "Rate \(rating) of 5 stars"
                                ).accessibilityAddTraits(diary.rating == rating ? .isSelected : [])
                            }
                        }
                        if let rating = diary.rating {
                            HStack {
                                Text("\(rating) of 5 stars").font(ShogunTheme.Typography.caption)
                                    .foregroundStyle(ShogunTheme.muted)
                                Spacer()
                                Button("Clear rating") { edit(clearRating: true) }.font(
                                    ShogunTheme.Typography.caption)
                            }
                        } else {
                            Text("Not rated").font(ShogunTheme.Typography.caption).foregroundStyle(
                                ShogunTheme.muted)
                        }
                    }
                }
                if let viewings {
                    MovieViewingHistory(viewings: viewings, movieID: currentMovie.id)
                }
                if let collection {
                    if draft != nil {
                        Button("Save diary") {
                            guard let draft else { return }
                            saving = true
                            Task {
                                if await collection.saveDiary(draft) { self.draft = nil }
                                saving = false
                            }
                        }.disabled(saving).accessibilityIdentifier("collection.saveDiary")
                    }
                    CollectionFeedback(store: collection)
                    Text("Changes are saved online. Refresh to see changes from another device.")
                        .font(ShogunTheme.Typography.footnote).foregroundStyle(ShogunTheme.muted)
                } else {
                    Text("Demo changes stay in memory and reset when the app restarts.").font(
                        ShogunTheme.Typography.footnote
                    ).foregroundStyle(ShogunTheme.muted)
                }
            }.padding().disabled(saving)
        }.sheet(isPresented: $showsMovieActions, onDismiss: performMovieAction) {
            MovieDetailActionsSheet(movie: currentMovie, libraries: editableLibraries) { action in
                nextMovieAction = action
                showsMovieActions = false
            }
        }.sheet(isPresented: $choosingCover) {
            if let collection, let tmdbID = movie.tmdbID {
                MovieCoverPicker(movie: currentMovie, tmdbID: tmdbID, collection: collection)
            }
        }.sheet(item: $editingLibrary) { library in
            EditCopiesSheet(
                movie: movie, library: library,
                copies: store.copies(for: movie, libraryID: library.id))
        }.accessibilityIdentifier("movie.detail").shogunCanvas().navigationTitle("Movie")
            .navigationBarTitleDisplayMode(.inline)
            .shogunBackButton()
            .toolbar {
                if collection != nil {
                    ShogunIconToolbarItem(placement: .topBarTrailing) { movieActions }
                }
            }
            .alert("Remove from collection?", isPresented: $confirmingRemoval, presenting: removal)
        { intent in
            Button("Remove", role: .destructive) {
                saving = true
                Task {
                    let saved =
                        await collection?.editCopies(
                            libraryID: intent.library.id,
                            movieID: movie.id, expected: intent.expected, formats: []) == true
                    saving = false
                    removal = nil
                    if saved, intent.library.id == store.selectedLibraryID, draft == nil {
                        dismiss()
                    }
                }
            }
            Button("Cancel", role: .cancel) { removal = nil }
        } message: { intent in
            Text(
                "Remove all \(intent.expected.count) copies of \(movie.title) from \(intent.library.name)? Your viewing diary and copies in other libraries are kept."
            )
        }
    }
    private struct RemovalIntent {
        let library: MovieLibrary
        let expected: [OwnedCopy]
    }
    private var editableLibraries: [MovieLibrary] {
        store.writableLibraries.filter { !store.copies(for: movie, libraryID: $0.id).isEmpty }
    }
    private func requestRemoval(_ library: MovieLibrary) {
        removal = RemovalIntent(
            library: library, expected: store.copies(for: movie, libraryID: library.id))
        confirmingRemoval = true
    }
    private func performMovieAction() {
        guard let action = nextMovieAction else { return }
        nextMovieAction = nil
        switch action {
        case .changeCover: choosingCover = true
        case .updateCount(let library): editingLibrary = library
        case .remove(let library): requestRemoval(library)
        }
    }

    private var movieActions: some View {
        Button { showsMovieActions = true } label: {
            ShogunIcon(systemName: "ellipsis")
        }
        .accessibilityLabel("Movie actions").accessibilityIdentifier("movie.actions")
        .disabled(saving || collection?.isBusy == true)
    }
}

private enum MovieDetailAction {
    case changeCover
    case updateCount(MovieLibrary)
    case remove(MovieLibrary)
}

private struct MovieDetailActionsSheet: View {
    private enum LibraryAction {
        case updateCount, remove
    }

    let movie: Movie
    let libraries: [MovieLibrary]
    let select: (MovieDetailAction) -> Void
    @State private var libraryAction: LibraryAction?

    var body: some View {
        MovieActionsSheet(movie: movie, titleIdentifier: "movie.actions.title", compactHeight: 290) {
            if let libraryAction {
                ShogunActionRow("Back to actions", icon: "chevron.backward") {
                    self.libraryAction = nil
                }
                ForEach(libraries) { library in
                    ShogunActionRow(
                        "\(library.name)", icon: "film",
                        role: libraryAction == .remove ? .destructive : nil
                    ) {
                        select(libraryAction == .remove ? .remove(library) : .updateCount(library))
                    }
                }
            } else {
                if movie.tmdbID != nil {
                    ShogunActionRow("Change cover", icon: "photo") { select(.changeCover) }
                        .accessibilityIdentifier("movie.changeCover")
                }
                ShogunActionRow("Update count", icon: "number") { chooseLibrary(for: .updateCount) }
                    .disabled(libraries.isEmpty)
                    .accessibilityIdentifier("movie.updateCount")
                ShogunActionRow("Remove from collection", icon: "trash", role: .destructive) {
                    chooseLibrary(for: .remove)
                }
                .disabled(libraries.isEmpty)
                .accessibilityIdentifier("movie.removeFromCollection")
            }
        }
    }

    private func chooseLibrary(for action: LibraryAction) {
        if libraries.count == 1, let library = libraries.first {
            select(action == .remove ? .remove(library) : .updateCount(library))
        } else {
            libraryAction = action
        }
    }
}

private struct EditCopiesSheet: View {
    let movie: Movie
    let library: MovieLibrary
    let copies: [OwnedCopy]
    @Environment(\.collection) private var collection
    @Environment(\.dismiss) private var dismiss
    @State private var expected: [OwnedCopy] = []
    @State private var quantities: [MovieFormat: Int] = [:]
    @State private var saving = false
    private var formats: [MovieFormat] {
        MovieFormat.allCases.flatMap {
            Array(repeating: $0, count: max(0, quantities[$0] ?? 0))
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        Text(movie.title)
                        Text(library.name).foregroundStyle(ShogunTheme.muted)
                    }
                    Section("Copies") {
                        ForEach(MovieFormat.allCases) { format in
                            Stepper(
                                "\(format.rawValue): \(quantities[format] ?? 0)",
                                value: Binding(
                                    get: { quantities[format] ?? 0 },
                                    set: { quantities[format] = $0 }),
                                in: 0...max(99, copies.count)
                            )
                            .accessibilityIdentifier("editCopies.\(format.id)")
                        }
                        Text(
                            "\(formats.count) copies total (maximum 99). Zero removes this movie from this library."
                        )
                        .font(ShogunTheme.Typography.footnote)
                    }
                    if let collection { CollectionFeedback(store: collection) }

                }.listRowBackground(ShogunTheme.surface)
            }.shogunListCanvas().navigationTitle("Edit copies").navigationBarTitleDisplayMode(
                .inline
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saving = true
                        Task {
                            if await collection?.editCopies(
                                libraryID: library.id, movieID: movie.id, expected: expected,
                                formats: formats) == true
                            {
                                dismiss()
                            }
                            saving = false
                        }
                    }.disabled(saving || formats.count > 99).accessibilityIdentifier(
                        "editCopies.save")
                }
            }
        }.disabled(saving).interactiveDismissDisabled(saving)
            .onAppear {
                expected = copies
                quantities = Dictionary(grouping: copies, by: \.format).mapValues(\.count)
            }
    }
}
