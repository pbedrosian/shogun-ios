import SwiftUI

struct LibraryHeaderControls: View {
    @EnvironmentObject private var store: CatalogStore
    let onInteraction: () -> Void
    let canAdd: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: ShogunTheme.Spacing.compact) {
            ShogunWordmark()
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityIdentifier("library.brand")
            HStack(alignment: .center, spacing: ShogunTheme.Spacing.tight) {
                Text((store.selectedLibrary?.name ?? "Libraries")).font(
                    ShogunTheme.Typography.title
                )
                .lineLimit(2).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                LibraryViewOptions(onInteraction: onInteraction)
                if canAdd {
                    Button {
                        onInteraction()
                        store.showingAddMovie = true
                    } label: {
                        ShogunIcon(systemName: "plus")
                    }.accessibilityLabel("Add movie").disabled(
                        store.writableLibraries.isEmpty)
                }
            }
        }
    }

}

struct LibrarySelectorControl: View {
    @EnvironmentObject private var store: CatalogStore
    let onInteraction: () -> Void
    var body: some View {
        Menu {
            Picker("Library", selection: $store.selectedLibraryID) {
                ForEach(store.libraries) {
                    Text($0.name).lineLimit(1).truncationMode(.tail).tag($0.id)
                }
            }
        } label: {
            HStack {
                Image(
                    systemName: (store.selectedLibrary?.isShared ?? false)
                        ? "person.2" : "person")
                Text((store.selectedLibrary?.name ?? "Libraries")).fontWeight(.semibold)
                    .lineLimit(1).truncationMode(.tail)
                Spacer()
                Image(systemName: "chevron.down").font(
                    ShogunTheme.Typography.disclosure)
            }.font(ShogunTheme.Typography.body).foregroundStyle(ShogunTheme.ink)
                .shogunSurface(padding: ShogunTheme.Spacing.selector)
        }.accessibilityLabel(
            "Select library, \((store.selectedLibrary?.name ?? "Libraries"))"
        ).accessibilityIdentifier("library.selector")
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0)
                    .onChanged { _ in onInteraction() })
    }

}

struct LibrarySearchControl: View {
    @EnvironmentObject private var store: CatalogStore
    let onInteraction: () -> Void
    var body: some View {
        HStack(spacing: ShogunTheme.Spacing.medium) {
            Image(systemName: "magnifyingglass").foregroundStyle(ShogunTheme.muted)
            TextField("Search this library", text: $store.libraryQuery).font(
                ShogunTheme.Typography.body
            ).autocorrectionDisabled()
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0)
                        .onChanged { _ in onInteraction() })
            if !store.libraryQuery.isEmpty {
                Button {
                    onInteraction()
                    store.libraryQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }.accessibilityLabel("Clear search")
            }
        }.shogunSurface()
    }

}

struct LibraryFilterSummary: View {
    @EnvironmentObject private var store: CatalogStore
    let onInteraction: () -> Void
    @Environment(\.collection) private var collection
    let movieCount: Int
    var body: some View {
        Text("\(movieCount) \(movieCount == 1 ? "movie" : "movies")")
            .font(ShogunTheme.Typography.caption).foregroundStyle(ShogunTheme.muted)
        if !store.libraryFormats.isEmpty {
            HStack {
                Text(
                    MovieFormat.allCases.filter { store.libraryFormats.contains($0) }
                        .map(\.rawValue).joined(separator: " · ")
                )
                .font(ShogunTheme.Typography.caption)
                .foregroundStyle(ShogunTheme.muted)
                Spacer()
                Button("Clear filters") {
                    onInteraction()
                    store.libraryFormats.removeAll()
                }
            }
        }
        if let collection {
            CollectionFeedback(store: collection, showsRefreshButton: false)
        }
    }

}

private struct LibraryViewOptions: View {
    @EnvironmentObject private var store: CatalogStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsOptions = false
    let onInteraction: () -> Void

    var body: some View {
        Button {
            onInteraction()
            showsOptions = true
        } label: {
            ShogunIcon(
                systemName: "line.3.horizontal.decrease",
                font: ShogunTheme.Typography.viewIcon)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Library view options")
        .accessibilityIdentifier("library.viewOptions")
        .accessibilityValue("\(typeSize.isAccessibilitySize ? 2 : store.libraryColumns)")
        .sheet(isPresented: $showsOptions) { LibraryOptionsSheet() }
    }
}

private struct LibraryOptionsSheet: View {
    private enum Page: String {
        case sort = "Sort & filter"
        case formats = "Formats"
        case layout = "View Options"
    }

    @EnvironmentObject private var store: CatalogStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = Page.sort

    var body: some View {
        ShogunActionSheet(detents: [.height(440), .large]) {
            HStack {
                if page != .sort {
                    Button { page = .sort } label: {
                        ShogunIcon(systemName: "chevron.backward").contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to sort and filter")
                }
                Text(page.rawValue)
                    .font(ShogunTheme.Typography.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { dismiss() }
                    .frame(minHeight: ShogunTheme.Size.touchTarget)
                    .accessibilityIdentifier("library.options.done")
            }
        } actions: {
            switch page {
            case .sort: sortOptions
            case .formats: formatOptions
            case .layout: layoutOptions
            }
        }
    }

    private var sortOptions: some View {
        Group {
            ForEach(LibrarySort.allCases) { sort in
                let selected = store.librarySort == sort
                ShogunActionRow(
                    LocalizedStringKey(sort.rawValue), icon: selected ? "checkmark.circle.fill" : "circle"
                ) {
                    store.selectLibrarySort(sort)
                }
                .accessibilityValue(selected ? "Selected" : "Not selected")
            }
            ShogunActionRow("Formats", icon: "opticaldisc") { page = .formats }
            ShogunActionRow("View Options", icon: "square.grid.2x2") { page = .layout }
        }
    }

    private var formatOptions: some View {
        Group {
            ForEach(MovieFormat.allCases) { format in
                let selected = store.libraryFormats.contains(format)
                ShogunActionRow(
                    LocalizedStringKey(format.rawValue), icon: selected ? "checkmark.circle.fill" : "circle"
                ) {
                    if selected {
                        store.libraryFormats.remove(format)
                    } else {
                        store.libraryFormats.insert(format)
                    }
                }
                .accessibilityValue(selected ? "Selected" : "Not selected")
            }
            ShogunActionRow("Clear filters", icon: "xmark") { store.libraryFormats.removeAll() }
                .disabled(store.libraryFormats.isEmpty)
                .accessibilityIdentifier("library.options.clearFilters")
        }
    }

    private var layoutOptions: some View {
        Group {
            ShogunActionRow("Zoom In", icon: "plus.magnifyingglass") {
                withAnimation(reduceMotion ? nil : .default) { store.zoomIn() }
            }
            .disabled(store.libraryColumns <= 2 || typeSize.isAccessibilitySize)
            ShogunActionRow("Zoom Out", icon: "minus.magnifyingglass") {
                withAnimation(reduceMotion ? nil : .default) { store.zoomOut() }
            }
            .disabled(store.libraryColumns >= 5 || typeSize.isAccessibilitySize)
            Text(
                typeSize.isAccessibilitySize
                    ? "2 columns for larger text" : "\(store.libraryColumns) posters per row"
            )
            .font(ShogunTheme.Typography.footnote)
            .foregroundStyle(ShogunTheme.muted)
        }
    }
}
