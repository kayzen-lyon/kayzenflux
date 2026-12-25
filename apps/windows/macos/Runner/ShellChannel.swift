import Cocoa
import FlutterMacOS
import UserNotifications

/// Fenêtre, barre des menus, Dock, notifications et liens : même canal que sous Windows
/// (lib/services/shell.dart).
final class ShellChannel: NSObject, NSWindowDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
  private unowned let window: NSWindow
  private let channel: FlutterMethodChannel
  private(set) var ready = false
  private(set) var placed = false
  private(set) var quitting = false
  private var terminating = false
  private var early: [String] = []
  private var status: NSStatusItem?
  private var clipboard: Timer?
  private var lastDown: NSEvent?
  private var lastZoom = Date.distantPast
  private var normal = NSRect.zero

  init(window: NSWindow, messenger: FlutterBinaryMessenger) {
    self.window = window
    channel = FlutterMethodChannel(name: "flux/shell", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
      self?.lastDown = event
      return event
    }
  }

  // MARK: Appels de l'application

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let map = call.arguments as? [String: Any]
    switch call.method {
    case "info":
      ready = true
      result([
        "animations": !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
        "downloads": FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory(),
      ])
      if !early.isEmpty { receive(early) }
      early = []
      return
    case "minimize": window.miniaturize(nil)
    case "toggleMaximize":
      // Un double-clic sur le haut de la fenêtre peut aussi être traité par macOS.
      if Date().timeIntervalSince(lastZoom) > 0.5 { window.zoom(nil) }
      lastZoom = Date()
    case "drag":
      if let event = lastDown { window.performDrag(with: event) }
    case "fullscreen":
      if (call.arguments as? Bool ?? false) != window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
    case "hide": window.orderOut(nil)
    case "show": show()
    case "quit":
      quitting = true
      DispatchQueue.main.async { [self] in terminating ? NSApp.reply(toApplicationShouldTerminate: true) : NSApp.terminate(nil) }
    case "getPlacement":
      let zoomed = isZoomed, f = zoomed && normal.width > 0 ? normal : window.frame
      result([Int(f.minX), Int(f.minY), Int(f.width), Int(f.height), zoomed ? 1 : 0])
      return
    case "setPlacement": place(call.arguments as? [Int])
    case "setTray": setTray(map ?? [:])
    case "notify": notify(map?["title"] as? String ?? "", map?["body"] as? String ?? "")
    case "progress": progress(map?["state"] as? String ?? "none", map?["value"] as? Int ?? -1)
    case "watchClipboard": watchClipboard(call.arguments as? Bool ?? false)
    case "open":
      let target = call.arguments as? String ?? ""
      let url = target.hasPrefix("/") ? URL(fileURLWithPath: target) : URL(string: target)
      result(url.map { NSWorkspace.shared.open($0) } ?? false)
      return
    case "reveal": NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: call.arguments as? String ?? "/")])
    case "resizeTop": break
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }

  private var isZoomed: Bool { !window.styleMask.contains(.fullScreen) && window.isZoomed }

  private func place(_ p: [Int]?) {
    placed = true
    if let p = p, p.count == 5, p[2] >= 200 {
      let r = NSRect(x: p[0], y: p[1], width: p[2], height: p[3])
      if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r) }) {
        window.setFrame(r, display: true)
        if p[4] == 1, !window.isZoomed { window.zoom(nil) }
        return show()
      }
    }
    // Premier lancement ou écran débranché : fenêtre centrée, jamais plus grande que l'écran.
    if let area = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
      let w = min(1360, area.width - 40), h = min(900, area.height - 40)
      window.setFrame(NSRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h), display: true)
    }
    show()
  }

  func show() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func requestQuit() {
    terminating = true
    channel.invokeMethod("quitRequested", arguments: nil)
  }

  func menu(_ page: String) {
    show()
    channel.invokeMethod("menu", arguments: page)
  }

  func receive(_ links: [String]) {
    guard ready else { return early.append(contentsOf: links) }
    if placed { show() }
    channel.invokeMethod("arguments", arguments: links.joined(separator: "\n"))
  }

  // MARK: Barre des menus

  private func setTray(_ map: [String: Any]) {
    let item = status ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if status == nil {
      let key = FlutterDartProject.lookupKey(forAsset: "assets/images/flux-mark-light.png")
      let image = Bundle.main.path(forResource: key, ofType: nil).flatMap(NSImage.init(contentsOfFile:))
      image?.size = NSSize(width: 20, height: 16)
      image?.isTemplate = true
      item.button?.image = image
      if image == nil { item.button?.title = "Flux" }
      status = item
    }
    item.button?.toolTip = map["tooltip"] as? String
    let menu = NSMenu()
    menu.autoenablesItems = false
    for entry in map["items"] as? [[String: Any]] ?? [] {
      let id = entry["id"] as? Int ?? 0
      if id == 0 {
        menu.addItem(.separator())
        continue
      }
      let line = NSMenuItem(title: entry["label"] as? String ?? "", action: #selector(trayItem(_:)), keyEquivalent: "")
      line.target = self
      line.tag = id
      line.isEnabled = entry["enabled"] as? Bool ?? true
      menu.addItem(line)
    }
    item.menu = menu
  }

  @objc private func trayItem(_ sender: NSMenuItem) { channel.invokeMethod("trayItem", arguments: sender.tag) }

  // MARK: Notifications et Dock

  private func notify(_ title: String, _ body: String) {
    let center = UNUserNotificationCenter.current()
    center.delegate = self
    center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
      guard granted else { return }
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
    DispatchQueue.main.async { [self] in
      show()
      channel.invokeMethod("notificationClick", arguments: nil)
      done()
    }
  }

  private func progress(_ state: String, _ value: Int) {
    let tile = NSApp.dockTile
    if state == "none" {
      tile.contentView = nil
    } else {
      let view = tile.contentView as? DockProgress ?? DockProgress(frame: NSRect(origin: .zero, size: tile.size))
      view.value = value < 0 ? nil : CGFloat(value) / 1000
      tile.contentView = view
    }
    tile.display()
  }

  // MARK: Presse-papiers

  private func watchClipboard(_ on: Bool) {
    clipboard?.invalidate()
    clipboard = nil
    guard on else { return }
    var seen = NSPasteboard.general.changeCount
    clipboard = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      let now = NSPasteboard.general.changeCount
      if now != seen {
        seen = now
        self?.channel.invokeMethod("clipboard", arguments: nil)
      }
    }
  }

  // MARK: Fenêtre

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    channel.invokeMethod("closeRequested", arguments: nil)
    return false
  }

  func windowWillUseStandardFrame(_ window: NSWindow, defaultFrame: NSRect) -> NSRect {
    if !window.isZoomed { normal = window.frame }
    return defaultFrame
  }

  func windowDidBecomeKey(_ notification: Notification) { channel.invokeMethod("focused", arguments: true) }
  func windowDidResignKey(_ notification: Notification) { channel.invokeMethod("focused", arguments: false) }
  func windowDidResize(_ notification: Notification) { channel.invokeMethod("maximized", arguments: isZoomed) }
  func windowDidEndLiveResize(_ notification: Notification) { channel.invokeMethod("moved", arguments: nil) }
  func windowDidMove(_ notification: Notification) {
    if placed { channel.invokeMethod("moved", arguments: nil) }
  }
}

/// Icône du Dock avec une barre de progression.
private final class DockProgress: NSView {
  var value: CGFloat?

  override func draw(_ dirtyRect: NSRect) {
    NSApp.applicationIconImage.draw(in: bounds)
    let bar = NSRect(x: bounds.width * 0.12, y: bounds.height * 0.1, width: bounds.width * 0.76, height: bounds.height * 0.09)
    NSColor.black.withAlphaComponent(0.6).setFill()
    NSBezierPath(roundedRect: bar, xRadius: bar.height / 2, yRadius: bar.height / 2).fill()
    guard let value = value else { return }
    let done = NSRect(x: bar.minX + 1.5, y: bar.minY + 1.5, width: max(bar.height - 3, (bar.width - 3) * value), height: bar.height - 3)
    NSColor(red: 0.91, green: 0.60, blue: 0.40, alpha: 1).setFill()
    NSBezierPath(roundedRect: done, xRadius: done.height / 2, yRadius: done.height / 2).fill()
  }
}
