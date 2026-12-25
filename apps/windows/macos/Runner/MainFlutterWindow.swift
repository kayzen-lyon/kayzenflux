import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private(set) var shell: ShellChannel?

  override func awakeFromNib() {
    let controller = FlutterViewController()
    let frame = self.frame
    contentViewController = controller
    setFrame(frame, display: true)
    // Le contenu monte jusqu'en haut ; les trois boutons de macOS restent en place.
    styleMask.insert(.fullSizeContentView)
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    title = "KAYZEN Flux"
    contentMinSize = NSSize(width: 760, height: 560)
    collectionBehavior.insert(.fullScreenPrimary)
    RegisterGeneratedPlugins(registry: controller)
    shell = ShellChannel(window: self, messenger: controller.engine.binaryMessenger)
    delegate = shell
    super.awakeFromNib()
  }

  /// La fenêtre n'apparaît qu'une fois placée par l'application, sans cadre vide au démarrage.
  override func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    // Masquer repasse par ici avec « out » : sans ce contrôle, l'appel se répéterait sans fin.
    if place != .out, shell?.placed != true { setIsVisible(false) }
  }
}
