import SwiftUI

/// Which page the panel is showing.
@Observable
final class PanelPresentation {
    var showsSettings = false
}

extension View {
    /// The navy of the logo when selected, a faint disc otherwise. Content is white in both.
    /// The thin rim separates navy from the glass on dark desktops.
    func selectionDisc(_ isOn: Bool) -> some View {
        let navy = LinearGradient(colors: [Color(.sRGB, red: 0.13, green: 0.28, blue: 0.58), Color(.sRGB, red: 0.05, green: 0.13, blue: 0.31)], startPoint: .top, endPoint: .bottom)
        return background(isOn ? AnyShapeStyle(navy) : AnyShapeStyle(.white.opacity(0.14)), in: .circle)
            .overlay { Circle().strokeBorder(.white.opacity(isOn ? 0.35 : 0), lineWidth: 1) }
    }
}

/// A Control Center style tile: content sits directly inside standard Liquid Glass.
/// `.clear` is avoided because text behind it stays legible and mixes with the content.
/// The opening animation lives in StatusItemController, not here;
/// the glass is not recomputed on every frame, which keeps it smooth.
extension View {
    func glassTile(_ shape: some Shape, interactive: Bool = false, tint: Color? = nil) -> some View {
        glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
    }

    /// Glass shapes with the same ID morph into each other between pages.
    func glassTile(_ shape: some Shape, interactive: Bool = false, id: String, in namespace: Namespace.ID) -> some View {
        glassTile(shape, interactive: interactive).glassEffectID(id, in: namespace)
    }
}

/// Content and hit area; the caller adds the glass with `glassTile`.
struct RoundButton: View {
    let title: LocalizedStringKey
    let symbol: String
    var isBusy = false
    var size: CGFloat = 64
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isBusy {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: symbol).font(.system(size: size * 0.3, weight: .medium))
                }
            }
            .frame(width: size, height: size)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .help(title)
        .accessibilityLabel(title)
    }
}
