import SwiftUI

struct ProfileCropView: View {
    let image: CGImage
    let slot: ProfileArtworkSlot
    let onUse: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var crop = ProfileArtworkCrop()
    @GestureState private var drag: CGSize = .zero
    @GestureState private var magnification: CGFloat = 1
    @State private var error = false

    private var imageSize: CGSize { CGSize(width: image.width, height: image.height) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ShogunTheme.Spacing.large) {
                    GeometryReader { geometry in
                        let frame = adjustedCrop(
                            drag, magnification: magnification, in: geometry.size
                        )
                        .imageFrame(image: imageSize, in: geometry.size)
                        Image(decorative: image, scale: 1).resizable()
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.midX, y: frame.midY)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture()
                                    .updating($drag) { value, state, _ in state = value.translation
                                    }
                                    .onEnded {
                                        crop = adjustedCrop(
                                            $0.translation, magnification: 1, in: geometry.size)
                                    }
                            )
                            .simultaneousGesture(
                                MagnifyGesture()
                                    .updating($magnification) { value, state, _ in
                                        state = value.magnification
                                    }
                                    .onEnded { crop.zoom = clampedZoom($0.magnification) }
                            )
                    }
                    .aspectRatio(slot.aspect, contentMode: .fit)
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: slot == .photo ? 1000 : ShogunTheme.Radius.control)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Image crop")
                    .accessibilityAction(named: Text("Zoom in")) { crop.zoom = clampedZoom(1.25) }
                    .accessibilityAction(named: Text("Zoom out")) { crop.zoom = clampedZoom(0.8) }
                    .accessibilityAction(named: Text("Move left")) { moveCrop(horizontal: -0.25) }
                    .accessibilityAction(named: Text("Move right")) { moveCrop(horizontal: 0.25) }
                    .accessibilityAction(named: Text("Move up")) { moveCrop(vertical: -0.25) }
                    .accessibilityAction(named: Text("Move down")) { moveCrop(vertical: 0.25) }
                    Text("Drag to reposition and pinch to zoom.")
                        .font(ShogunTheme.Typography.body)
                    if error {
                        Text("Couldn’t prepare that crop. Try again.")
                            .foregroundStyle(ShogunTheme.error)
                    }
                }
                .padding(ShogunTheme.Spacing.screen)
            }
            .shogunCanvas()
            .navigationTitle(slot == .photo ? "Adjust profile photo" : "Adjust banner")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button("Cancel") { dismiss() }
                    Spacer()
                    Button("Apply", action: useImage).buttonStyle(.borderedProminent)
                }
                .padding(ShogunTheme.Spacing.screen)
                .background(ShogunTheme.surface)
            }
        }
    }

    private func moveCrop(horizontal: CGFloat = 0, vertical: CGFloat = 0) {
        crop.horizontal = min(1, max(-1, crop.horizontal + horizontal))
        crop.vertical = min(1, max(-1, crop.vertical + vertical))
    }

    private func clampedZoom(_ magnification: CGFloat) -> CGFloat {
        min(4, max(1, crop.zoom * magnification))
    }

    private func adjustedCrop(
        _ translation: CGSize, magnification: CGFloat, in frame: CGSize
    ) -> ProfileArtworkCrop {
        var result = crop
        result.zoom = clampedZoom(magnification)
        let excess = result.overflow(image: imageSize, frame: frame)
        if excess.width > 0 {
            result.horizontal = min(1, max(-1, crop.horizontal + translation.width / excess.width))
        }
        if excess.height > 0 {
            result.vertical = min(1, max(-1, crop.vertical + translation.height / excess.height))
        }
        return result
    }

    private func useImage() {
        do {
            onUse(try ProfileArtworkPreparation.prepare(image, slot: slot, crop: crop))
            dismiss()
        } catch {
            self.error = true
        }
    }
}
