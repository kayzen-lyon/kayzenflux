import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var shell: ShellChannel? { (mainFlutterWindow as? MainFlutterWindow)?.shell }

  override func applicationWillFinishLaunching(_ notification: Notification) {
    super.applicationWillFinishLaunching(notification)
    NSApp.mainMenu = buildMenu()
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

  /// Quitter passe par l'application : elle arrête la file et enregistre ses listes d'abord.
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let shell = shell, shell.ready, !shell.quitting else { return .terminateNow }
    shell.requestQuit()
    return .terminateLater
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    shell?.show()
    return false
  }

  /// Liens kayzenflux:// envoyés par le navigateur ou l'extension.
  override func application(_ application: NSApplication, open urls: [URL]) {
    shell?.receive(urls.map { $0.absoluteString })
  }

  @objc private func openAbout() { shell?.menu("about") }
  @objc private func openSettings() { shell?.menu("settings") }

  private func buildMenu() -> NSMenu {
    let main = NSMenu()
    func add(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
      let holder = NSMenuItem(), menu = NSMenu(title: title)
      items.forEach(menu.addItem)
      holder.submenu = menu
      main.addItem(holder)
      return menu
    }
    func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
      let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
      i.keyEquivalentModifierMask = modifiers
      return i
    }
    let about = item("À propos de KAYZEN Flux", #selector(openAbout)), settings = item("Paramètres…", #selector(openSettings), ",")
    about.target = self
    settings.target = self
    _ = add("KAYZEN Flux", [
      about, .separator(), settings, .separator(),
      item("Masquer KAYZEN Flux", #selector(NSApplication.hide(_:)), "h"),
      item("Masquer les autres", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
      item("Tout afficher", #selector(NSApplication.unhideAllApplications(_:))),
      .separator(),
      item("Quitter KAYZEN Flux", #selector(NSApplication.terminate(_:)), "q"),
    ])
    _ = add("Édition", [
      item("Annuler", Selector(("undo:")), "z"), item("Rétablir", Selector(("redo:")), "z", [.command, .shift]), .separator(),
      item("Couper", #selector(NSText.cut(_:)), "x"), item("Copier", #selector(NSText.copy(_:)), "c"),
      item("Coller", #selector(NSText.paste(_:)), "v"), item("Tout sélectionner", #selector(NSText.selectAll(_:)), "a"),
    ])
    NSApp.windowsMenu = add("Fenêtre", [
      item("Fermer", #selector(NSWindow.performClose(_:)), "w"),
      item("Placer dans le Dock", #selector(NSWindow.performMiniaturize(_:)), "m"),
      item("Réduire/agrandir", #selector(NSWindow.performZoom(_:))),
      item("Activer le mode plein écran", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
    ])
    return main
  }
}
