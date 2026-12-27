import AppKit
import SwiftUI

@main
struct YolvaktiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // Arayüzün tamamı menü çubuğu panelindedir; bu sahne yalnızca düzen menüsünü (⌘V vb.) sağlar.
        Settings { EmptyView() }
            .commands { CommandGroup(replacing: .appSettings) {} }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = StatusItemController(model: model)
        model.start()
    }

    /// Widget'a tıklanınca yeni ölçüm alınır.
    func application(_ application: NSApplication, open urls: [URL]) {
        if urls.contains(where: { $0.scheme == "yolvakti" }) { model.measureFromLink() }
    }
}
