import AppKit
import SwiftUI

/// Menü çubuğu öğesi ve altında açılan saydam panel.
/// MenuBarExtra kendi arka planını çizdiği için karoların tek tek süzülmesine izin vermez.
final class StatusItemController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var panel: GlassPanel?
    private var clickMonitor: Any?
    private var closedAt = Date.distantPast

    init(model: AppModel) {
        self.model = model
        super.init()
        guard let button = item.button else { return }
        button.image = NSImage(named: "MenuBarIcon")
        button.imagePosition = .imageLeading
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        button.setAccessibilityLabel("Yolvakti")
        button.target = self
        button.action = #selector(toggle)
        Task { [weak self, model] in
            for await text in Observations({ model.menuBarText }) { self?.item.button?.title = text ?? "" }
        }
    }

    @objc private func toggle() {
        if panel != nil { return close() }
        // Simgeye tıklamak odağı kaybettirip paneli zaten kapatmış olabilir; yeniden açma.
        guard Date.now.timeIntervalSince(closedAt) > 0.3 else { return }
        open()
    }

    private func open() {
        // Pencere sabit boydadır; sayfa geçişinde yalnız karolar hareket eder. Saydam alan tıklamayı alttaki uygulamaya bırakır.
        let height = min(720, (item.button?.window?.screen ?? .main)?.visibleFrame.height ?? 720)
        let root = PanelView(model: model, presentation: PanelPresentation()).frame(height: height, alignment: .top)
        // İçerik her açılışta kurulur, kapanınca bellekten çıkar.
        let panel = GlassPanel(rootView: NSHostingView(rootView: root))
        panel.delegate = self
        self.panel = panel
        place()
        panel.present()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func close() {
        guard let panel else { return }
        self.panel = nil
        closedAt = .now
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        panel.delegate = nil
        panel.dismiss()
    }

    private func place() {
        guard let panel, let anchor = item.button?.window, let screen = anchor.screen ?? .main else { return }
        let size = panel.frame.size, area = screen.visibleFrame
        let x = min(max(anchor.frame.midX - size.width / 2, area.minX), area.maxX - size.width)
        panel.setFrameOrigin(NSPoint(x: x, y: anchor.frame.minY - size.height))
    }

    func windowDidResignKey(_ notification: Notification) { close() }
}

final class GlassPanel: NSPanel {
    convenience init(rootView: NSView) {
        let size = rootView.fittingSize
        self.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Hareket bu düz kapsayıcının katmanına uygulanır; SwiftUI içeriği hareket boyunca yeniden çizilmez.
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.wantsLayer = true
        rootView.frame = container.bounds
        rootView.autoresizingMask = [.width, .height]
        container.addSubview(rootView)
        contentView = container
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Denetim Merkezi gibi, sistem açık temadayken de beyaz içerik.
        appearance = NSAppearance(named: .darkAqua)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    /// Önce görünmezken tam çizilir, sonra iğnenin altından hafif bir yaylanmayla gelir.
    func present() {
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        displayIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            guard let self, !self.ignoresMouseEvents else { return }
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let layer = self.contentView?.layer {
                let spring = CASpringAnimation(perceptualDuration: 0.38, bounce: 0.18)
                spring.keyPath = "transform"
                spring.fromValue = Self.raised(layer.bounds, anchor: layer.anchorPoint)
                spring.toValue = CATransform3DIdentity
                spring.duration = spring.settlingDuration
                layer.add(spring, forKey: "acilis")
            }
            self.fade(to: 1, duration: 0.16)
        }
    }

    /// Bulunduğu yerde söner ve bellekten çıkar.
    func dismiss() {
        ignoresMouseEvents = true
        fade(to: 0, duration: 0.14) { [self] in
            orderOut(nil)
            contentView = nil
        }
    }

    /// Cam bozulmasın diye saydamlık katmana değil pencereye uygulanır.
    private func fade(to alpha: CGFloat, duration: TimeInterval, completion: (@MainActor () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { completion?() }
        }
    }

    /// Üst ortası sabit kalacak biçimde %92 ölçek, 10 punto yukarıda.
    private static func raised(_ bounds: CGRect, anchor: CGPoint) -> CATransform3D {
        let scale = 0.92
        let topX = bounds.width * (0.5 - anchor.x), topY = bounds.height * (1 - anchor.y)
        var transform = CATransform3DMakeTranslation(topX * (1 - scale), topY * (1 - scale) + 10, 0)
        transform = CATransform3DScale(transform, scale, scale, 1)
        return transform
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { resignKey() }
}
