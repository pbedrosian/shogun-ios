import SwiftUI

/// Shared icon label for header Buttons and Menus, including a full touch target.
struct ShogunIcon: View {
    let systemName: String
    var font: Font = ShogunTheme.Typography.actionIcon
    var body: some View {
        Image(systemName: systemName).font(font)
            .frame(width: ShogunTheme.Size.touchTarget, height: ShogunTheme.Size.touchTarget)
    }
}

/// Displays the approved artwork without recreating its lettering in a font.
struct ShogunWordmark: View {
    var width: CGFloat = ShogunTheme.Brand.compactWidth

    var body: some View {
        Image("ShogunWordmark")
            .resizable()
            .scaledToFill()
            .frame(width: width, height: width / ShogunTheme.Brand.aspectRatio)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: ShogunTheme.Radius.poster))
            .accessibilityLabel("Shogun")
            .accessibilityAddTraits(.isImage)
    }
}

struct ShogunInlineProgressView: View {
    private let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        HStack(spacing: ShogunTheme.Spacing.small) {
            ProgressView()
                .controlSize(.small)
            Text(title)
                .font(ShogunTheme.Typography.footnote)
                .foregroundStyle(ShogunTheme.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
    }
}

/// The approved chrome loading loop, rendered natively at the current appearance.
struct ShogunLoadingView: View {
    let label: LocalizedStringKey
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ label: LocalizedStringKey) { self.label = label }

    var body: some View {
        VStack(spacing: ShogunTheme.Spacing.regular) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
                let phase =
                    reduceMotion
                    ? 0
                    : context.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: ShogunTheme.Loading.cycleDuration)
                        / ShogunTheme.Loading.cycleDuration
                VStack(spacing: ShogunTheme.Spacing.control) {
                    ShogunWordmark()
                        .opacity(reduceMotion ? 1 : 0.95 + 0.05 * cos(phase * .pi * 2))
                        .overlay {
                            if !reduceMotion, phase < ShogunTheme.Loading.sweepFraction {
                                GeometryReader { geometry in
                                    LinearGradient(
                                        colors: [.clear, .white.opacity(0.55), .clear],
                                        startPoint: .leading, endPoint: .trailing
                                    )
                                    .frame(width: geometry.size.width / 4)
                                    .offset(
                                        x: geometry.size.width
                                            * (phase / ShogunTheme.Loading.sweepFraction * 1.5
                                                - 0.25))
                                }
                                .mask { ShogunWordmark() }
                            }
                        }
                    HStack(spacing: ShogunTheme.Spacing.small) {
                        ForEach(0..<3) { index in
                            let pulse =
                                reduceMotion
                                ? 0.5
                                : pow(max(0, cos(phase * .pi * 2 - Double(index) * 0.8)), 3)
                            Circle().fill(ShogunTheme.accent)
                                .frame(
                                    width: ShogunTheme.Loading.dotSize,
                                    height: ShogunTheme.Loading.dotSize
                                )
                                .opacity(0.2 + 0.75 * pulse)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, ShogunTheme.Spacing.regular)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue("In progress")
    }
}

struct ShogunActionSheet<Header: View, Actions: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let detents: Set<PresentationDetent>
    @ViewBuilder let header: () -> Header
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ShogunTheme.Spacing.control) {
                header()
                Divider()
                actions()
            }
            .padding(ShogunTheme.Spacing.screen)
        }
        .padding(.top, ShogunTheme.Spacing.control)
        .shogunCanvas()
        .presentationDetents(typeSize.isAccessibilitySize ? [.medium, .large] : detents)
        .presentationDragIndicator(.visible)
    }
}

struct ShogunActionRow: View {
    let title: LocalizedStringKey
    let icon: String
    let role: ButtonRole?
    let action: () -> Void

    init(_ title: LocalizedStringKey, icon: String, role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Label(title, systemImage: icon)
                .font(ShogunTheme.Typography.body)
                .foregroundStyle(role == .destructive ? ShogunTheme.error : ShogunTheme.ink)
                .frame(minHeight: ShogunTheme.Size.touchTarget)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
