import SwiftUI

private struct AccountUsernameEnvironmentKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var accountUsername: String? {
        get { self[AccountUsernameEnvironmentKey.self] }
        set { self[AccountUsernameEnvironmentKey.self] = newValue }
    }
}

struct UsernameSetupGate<Content: View>: View {
    @StateObject private var store: UsernameSetupStore
    @EnvironmentObject private var auth: AuthStore
    private let content: () -> Content

    init(service: UsernameSetupService, @ViewBuilder content: @escaping () -> Content) {
        _store = StateObject(wrappedValue: UsernameSetupStore(service: service))
        self.content = content
    }

    var body: some View {
        Group {
            if case .ready(let username) = store.phase {
                content().environment(\.accountUsername, username)
            } else {
                ScrollView {
                    VStack(spacing: ShogunTheme.Spacing.large) {
                        ShogunWordmark()
                        VStack(spacing: ShogunTheme.Spacing.regular) {
                            panel
                        }
                        .frame(maxWidth: .infinity)
                        .padding(ShogunTheme.Spacing.large)
                        .background(
                            ShogunTheme.surface,
                            in: RoundedRectangle(cornerRadius: ShogunTheme.Radius.authPanel)
                        )
                        if showsSignOut {
                            Button("Sign out", action: auth.signOut)
                                .buttonStyle(ShogunAuthTextButtonStyle())
                                .disabled(store.isClaiming)
                        }
                    }
                    .shogunAuthContent()
                }
                .shogunCanvas()
            }
        }
        .task { await store.load() }
    }

    private var showsSignOut: Bool {
        switch store.phase {
        case .choose, .loadFailed: true
        default: false
        }
    }

    @ViewBuilder private var panel: some View {
        switch store.phase {
        case .loading:
            ProgressView("Checking your account…")
                .padding(.vertical, ShogunTheme.Spacing.control)
        case .choose:
            UsernameSetupForm(store: store)
        case .confirmed(let username):
            UsernamePanelHeading(
                title: "Username saved", detail: "@\(username)",
                icon: "checkmark.circle", tint: ShogunTheme.success)
            Button("Continue to Library", action: store.continueToCollection)
                .buttonStyle(
                    ShogunAuthPrimaryButtonStyle(
                        minimumHeight: ShogunTheme.Size.touchTarget, verticalPadding: 0))
        case .loadFailed(let reason):
            UsernameLoadFailureView(reason: reason) { Task { await store.load() } }
        case .ready:
            EmptyView()
        }
    }
}

private struct UsernamePanelHeading: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let icon: String
    var tint = ShogunTheme.accent

    var body: some View {
        VStack(spacing: ShogunTheme.Spacing.medium) {
            Image(systemName: icon)
                .font(ShogunTheme.Typography.title)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
                .font(ShogunTheme.Typography.title)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(ShogunTheme.Typography.body)
                .foregroundStyle(ShogunTheme.muted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct UsernameLoadFailureView: View {
    let reason: UsernameSetupStore.LoadFailure
    let retry: () -> Void

    var body: some View {
        let message = copy
        UsernamePanelHeading(title: message.title, detail: message.detail, icon: message.icon)
        Button("Try again", action: retry)
            .buttonStyle(
                ShogunAuthPrimaryButtonStyle(
                    minimumHeight: ShogunTheme.Size.touchTarget, verticalPadding: 0))
    }

    private var copy: (title: LocalizedStringKey, detail: LocalizedStringKey, icon: String) {
        switch reason {
        case .setupUnavailable:
            (
                "Username setup is unavailable",
                "This server hasn’t enabled usernames yet. You’re still signed in. Try again once it’s ready.",
                "person.crop.circle.badge.exclamationmark"
            )
        case .connection:
            (
                "Check your connection",
                "Shogun couldn’t reach your account. Check your connection and try again.",
                "wifi.exclamationmark"
            )
        case .unexpected:
            (
                "Couldn’t load username setup",
                "Shogun couldn’t confirm your username. You’re still signed in. Try again in a moment.",
                "exclamationmark.circle"
            )
        }
    }
}

private struct UsernameSetupForm: View {
    @ObservedObject var store: UsernameSetupStore
    @State private var username = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: ShogunTheme.Spacing.regular) {
            UsernamePanelHeading(
                title: "Choose a username",
                detail: "Pick a name for your Shogun account, or let us generate one.",
                icon: "at")
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.small) {
                Text("Username").font(ShogunTheme.Typography.emphasizedBody)
                HStack {
                    Text("@").foregroundStyle(ShogunTheme.muted).accessibilityHidden(true)
                    TextField("film_fan", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .submitLabel(.done)
                        .accessibilityLabel("Username")
                        .accessibilityIdentifier("username.field")
                        .onSubmit { claim(username) }
                }
                .shogunAuthField()
                Text(store.error ?? "3–24 letters, numbers, or underscores.")
                    .font(ShogunTheme.Typography.footnote)
                    .foregroundStyle(store.error == nil ? ShogunTheme.muted : ShogunTheme.error)
                    .accessibilityIdentifier(
                        store.error == nil ? "username.hint" : "username.error")
            }
            Button("Save username") { claim(username) }
                .buttonStyle(
                    ShogunAuthPrimaryButtonStyle(
                        minimumHeight: ShogunTheme.Size.touchTarget, verticalPadding: 0)
                )
                .disabled(username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Generate a username") { claim(nil) }
                .buttonStyle(ShogunAuthTextButtonStyle())
            if store.isClaiming { ProgressView("Saving username…") }
        }
        .disabled(store.isClaiming)
    }

    private func claim(_ value: String?) {
        focused = false
        Task { await store.claim(value?.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }
}
