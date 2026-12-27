import SwiftUI

/// Panelin hangi sayfada olduğu.
@Observable
final class PanelPresentation {
    var showsSettings = false
}

extension Color {
    /// Beyaz daire üstündeki seçili yazı ve simge; beyazla kontrastı yüksek koyu mavi.
    static let selected = Color(.sRGB, red: 0, green: 0.32, blue: 0.78)
}

/// Denetim Merkezi karosu: içerik doğrudan standart Liquid Glass camın içindedir.
/// `.clear` cam odaktayken arkadaki yazıyı okunur bırakıp içeriğe karıştırdığı için kullanılmaz.
/// Açılış hareketi burada değil, StatusItemController'dadır;
/// cam kare kare yeniden hesaplanmadığı için hareket takılmaz.
extension View {
    func glassTile(_ shape: some Shape, interactive: Bool = false, tint: Color? = nil) -> some View {
        glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
    }

    /// Sayfa geçişinde aynı kimlikli camlar birbirine dönüşür.
    func glassTile(_ shape: some Shape, interactive: Bool = false, id: String, in namespace: Namespace.ID) -> some View {
        glassTile(shape, interactive: interactive).glassEffectID(id, in: namespace)
    }
}

/// İçerik ve dokunma alanı; camı çağıran yer `glassTile` ile verir.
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
