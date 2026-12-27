import SwiftUI

/// Panelin hangi sayfada olduğu.
@Observable
final class PanelPresentation {
    var showsSettings = false
}

extension View {
    /// Seçiliyken logonun lacivert zemini, değilken soluk daire. İçerik ikisinde de beyazdır.
    /// İnce kenar, laciverti koyu masaüstünde de camdan ayırır.
    func selectionDisc(_ isOn: Bool) -> some View {
        let navy = LinearGradient(colors: [Color(.sRGB, red: 0.13, green: 0.28, blue: 0.58), Color(.sRGB, red: 0.05, green: 0.13, blue: 0.31)], startPoint: .top, endPoint: .bottom)
        return background(isOn ? AnyShapeStyle(navy) : AnyShapeStyle(.white.opacity(0.14)), in: .circle)
            .overlay { Circle().strokeBorder(.white.opacity(isOn ? 0.35 : 0), lineWidth: 1) }
    }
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
