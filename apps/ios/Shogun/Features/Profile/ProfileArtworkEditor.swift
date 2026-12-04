import PhotosUI
import SwiftUI

@MainActor final class ProfileArtworkPresentation: ObservableObject {
    @Published var profile = ProfileDetails()
    @Published private(set) var loaded = false
    @Published private(set) var loadFailed = false
    private var loading = false

    func load(using service: ProfileArtworkService) async {
        guard !loading else { return }
        loading = true
        loadFailed = false
        defer { loading = false }
        do {
            let saved = try await service.loadDetails()
            try Task.checkCancellation()
            profile = saved
            loaded = true
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }
}

struct EditableProfileHeader: View {
    let profile: ProfileDetails
    let collectionItemCount: Int?
    let canEdit: Bool
    let edit: () -> Void
    let loadFailed: Bool
    let retry: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accountUsername) private var username
    @State private var shareCard: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: ShogunTheme.Spacing.small) {
            ZStack(alignment: .bottomLeading) {
                ProfileArtworkPreview(
                    slot: .banner, data: profile.artwork.banner,
                    bannerRadius: ShogunTheme.Radius.authPanel
                )
                .padding(.bottom, 30)
                ProfileArtworkPreview(slot: .photo, data: profile.artwork.photo)
                    .frame(width: 76, height: 76)
                    .padding(3)
                    .background(ShogunTheme.canvas, in: Circle())
            }
            Text(profile.name).font(ShogunTheme.Typography.profileTitle)
            if let username {
                Text("@\(username)")
                    .font(ShogunTheme.Typography.footnote.weight(.semibold))
                    .foregroundStyle(ShogunTheme.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("profile.username")
            }
            if let collectionItemCount {
                Text("^[\(collectionItemCount) item](inflect: true) in your collection")
                    .font(ShogunTheme.Typography.body)
                    .foregroundStyle(ShogunTheme.muted)
                    .accessibilityIdentifier("profile.collectionItemCount")
            }
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: ShogunTheme.Spacing.small))
                : AnyLayout(HStackLayout(spacing: ShogunTheme.Spacing.small))
            layout {
                Button(action: edit) {
                    Text("Edit profile")
                }
                .disabled(!canEdit)
                if let shareCard {
                    ShareLink(
                        item: shareCard, preview: SharePreview(profile.name, image: shareCard)
                    ) {
                        Text("Share profile")
                    }
                    .disabled(!canEdit)
                } else {
                    ShareLink(item: "\(profile.name) on Shogun", subject: Text("Shogun profile")) {
                        Text("Share profile")
                    }
                    .disabled(!canEdit)
                }
            }
            .buttonStyle(ProfileHeaderActionStyle())
            if loadFailed {
                Button("Retry loading profile images", action: retry)
                    .buttonStyle(.borderless)
            }
        }
        .padding(.bottom, ShogunTheme.Spacing.small)
        .task(id: profile) { shareCard = makeShareCard() }
    }

    private func makeShareCard() -> Image? {
        let content = VStack(alignment: .leading, spacing: ShogunTheme.Spacing.control) {
            Text("Shogun").font(ShogunTheme.Typography.headline)
            ProfileArtworkPreview(slot: .banner, data: profile.artwork.banner)
            HStack(spacing: ShogunTheme.Spacing.control) {
                ProfileArtworkPreview(slot: .photo, data: profile.artwork.photo)
                    .frame(width: 52, height: 52)
                Text(profile.name)
                    .font(ShogunTheme.Typography.profileTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(ShogunTheme.Spacing.screen)
        .frame(width: 320, alignment: .leading)
        .foregroundStyle(ShogunTheme.ink)
        .background(ShogunTheme.canvas)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

}

private struct ProfileHeaderActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(ShogunTheme.Typography.emphasizedBody)
            .multilineTextAlignment(.center)
            .padding(.horizontal, ShogunTheme.Spacing.small)
            .padding(.vertical, ShogunTheme.Spacing.compact)
            .frame(maxWidth: .infinity, minHeight: 34)
            .foregroundStyle(isEnabled ? ShogunTheme.ink : ShogunTheme.muted)
            .background(
                configuration.isPressed ? ShogunTheme.raised : ShogunTheme.surface, in: Capsule()
            )
            .overlay(Capsule().strokeBorder(ShogunTheme.boundary, lineWidth: 1))
            .frame(minHeight: ShogunTheme.Size.touchTarget)
            .contentShape(Rectangle())
    }
}

struct ProfileArtworkEditor: View {
    let service: ProfileArtworkService
    let onSaved: (ProfileDetails) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var baseline: ProfileDetails
    @State private var draft: ProfileDetails
    @State private var importing: ProfileArtworkSlot?
    @State private var cropSource: ProfileCropSource?
    @State private var pickerPresented = false
    @State private var pickerSlot: ProfileArtworkSlot?
    @State private var selection: PhotosPickerItem?
    @State private var saving = false
    @State private var errorMessage: String?

    init(
        profile: ProfileDetails, service: ProfileArtworkService,
        onSaved: @escaping (ProfileDetails) -> Void
    ) {
        self.service = service
        self.onSaved = onSaved
        _baseline = State(initialValue: profile)
        _draft = State(initialValue: profile)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ZStack(alignment: .bottomLeading) {
                        artworkMenu(.banner).padding(.bottom, 30)
                        artworkMenu(.photo)
                            .frame(width: 76, height: 76)
                            .padding(3)
                            .background(ShogunTheme.canvas, in: Circle())
                            .padding(.leading, ShogunTheme.Spacing.control)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(ShogunTheme.canvas)
                }
                Section("Name") {
                    TextField("Display name", text: $draft.displayName)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                }
                if importing != nil { ProgressView("Preparing image…") }
                if saving { ProgressView("Saving profile…") }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(ShogunTheme.error) }
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .scrollContentBackground(.hidden)
            .background(ShogunTheme.canvas)
            .disabled(saving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: save).disabled(saving || importing != nil)
                }
            }
        }
        .interactiveDismissDisabled(saving)
        .photosPicker(isPresented: $pickerPresented, selection: $selection, matching: .images)
        .task(id: selection) {
            if let selection, let pickerSlot { await importImage(selection, slot: pickerSlot) }
        }
        .fullScreenCover(item: $cropSource) { source in
            ProfileCropView(image: source.image, slot: source.slot) {
                draft.artwork[source.slot] = $0
                errorMessage = nil
            }
        }
    }

    private func artworkMenu(_ slot: ProfileArtworkSlot) -> some View {
        Menu {
            Button(slot == .photo ? "Choose photo" : "Choose banner", systemImage: "photo") {
                pickerSlot = slot
                pickerPresented = true
            }
            if let data = draft.artwork[slot] {
                Button("Adjust framing", systemImage: "crop") {
                    do {
                        cropSource = ProfileCropSource(
                            slot: slot, image: try ProfileArtworkPreparation.thumbnail(data))
                    } catch { reportImageFailure() }
                }
                Button(slot == .photo ? "Remove photo" : "Remove banner", role: .destructive) {
                    draft.artwork[slot] = nil
                    errorMessage = nil
                }
            }
        } label: {
            ProfileArtworkPreview(slot: slot, data: draft.artwork[slot])
                .overlay(alignment: slot == .photo ? .center : .topTrailing) {
                    Image(systemName: "camera")
                        .font(ShogunTheme.Typography.headline)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.65), in: Circle())
                        .padding(slot == .photo ? 0 : ShogunTheme.Spacing.small)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(slot == .photo ? "Edit profile photo" : "Edit banner")
        .disabled(importing != nil)
    }

    private func importImage(_ item: PhotosPickerItem, slot: ProfileArtworkSlot) async {
        importing = slot
        defer {
            importing = nil
            selection = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw ProfileArtworkPreparation.Failure.unreadable
            }
            let image = try await Task.detached(priority: .userInitiated) {
                try ProfileArtworkPreparation.thumbnail(data)
            }.value
            try Task.checkCancellation()
            cropSource = ProfileCropSource(slot: slot, image: image)
        } catch {
            if !Task.isCancelled { reportImageFailure() }
        }
    }

    private func reportImageFailure() {
        errorMessage = "Couldn’t use that image. Choose another photo."
    }

    private func save() {
        let name = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.unicodeScalars.count <= 120 else {
            errorMessage = "Display name must be 120 characters or fewer."
            return
        }
        let changes = Set(
            ProfileArtworkSlot.allCases.filter { baseline.artwork[$0] != draft.artwork[$0] })
        guard !changes.isEmpty || name != baseline.displayName else {
            dismiss()
            return
        }
        saving = true
        errorMessage = nil
        Task {
            defer { saving = false }
            do {
                if name != baseline.displayName {
                    try await service.saveName(name)
                    baseline.displayName = name
                    onSaved(baseline)
                }
                if !changes.isEmpty {
                    baseline.artwork = try await service.save(draft.artwork, changed: changes)
                    onSaved(baseline)
                }
                dismiss()
            } catch {
                errorMessage = "Couldn’t save all changes. Try saving again."
            }
        }
    }
}

private struct ProfileCropSource: Identifiable {
    let id = UUID()
    let slot: ProfileArtworkSlot
    let image: CGImage
}

private struct ProfileArtworkPreview: View {
    let slot: ProfileArtworkSlot
    let data: Data?
    var bannerRadius = ShogunTheme.Radius.control

    var body: some View {
        Color.clear
            .aspectRatio(slot.aspect, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    if let data, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .background(ShogunTheme.raised)
                    } else {
                        ShogunTheme.raised.overlay {
                            if slot == .photo {
                                Image(systemName: "person.crop.circle.fill")
                                    .resizable().scaledToFit()
                                    .foregroundStyle(ShogunTheme.accent)
                            }
                        }
                    }
                }
            }
            .clipShape(.rect(cornerRadius: slot == .photo ? 50 : bannerRadius))
            .accessibilityHidden(true)
    }
}
