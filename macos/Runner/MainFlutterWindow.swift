import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Configure calculator-style window size and prevent resizing/fullscreen
    configureWindowSize()

    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
  }

  /// Sets fixed calculator dimensions with smart scaling for high-resolution (4K) displays.
  private func configureWindowSize() {
    let baseWidth: CGFloat = 450
    let baseHeight: CGFloat = 900

    // Detect active display dimensions
    let screen = NSScreen.main ?? NSScreen.screens.first
    let visibleHeight = screen?.visibleFrame.height ?? 900
    let visibleWidth = screen?.visibleFrame.width ?? 1440

    // Adaptive scale factor: scale up on 4K / ultra-wide monitors
    var scale: CGFloat = 1.0
    if visibleHeight >= 1400 || visibleWidth >= 3000 {
      scale = 1.25 // 4K displays (562.5 x 1125 pt)
    } else if visibleHeight >= 1200 {
      scale = 1.15 // 1440p displays (517.5 x 1035 pt)
    }

    var targetWidth = baseWidth * scale
    var targetHeight = baseHeight * scale

    // Ensure window never exceeds available screen height (excluding Dock and Menu bar)
    let maxAllowedHeight = visibleHeight - 40
    if targetHeight > maxAllowedHeight {
      let ratio = maxAllowedHeight / targetHeight
      targetHeight = maxAllowedHeight
      targetWidth *= ratio
    }

    // Center window on screen
    if let screenFrame = screen?.visibleFrame {
      let originX = screenFrame.midX - (targetWidth / 2)
      let originY = screenFrame.midY - (targetHeight / 2)
      self.setFrame(NSRect(x: originX, y: originY, width: targetWidth, height: targetHeight), display: true)
    } else {
      self.setFrame(NSRect(x: 100, y: 100, width: targetWidth, height: targetHeight), display: true)
    }

    // Lock window size: disable resizing and native fullscreen expansion
    self.styleMask.remove(.resizable)
    self.collectionBehavior = [.fullScreenNone]
    self.minSize = NSSize(width: targetWidth, height: targetHeight)
    self.maxSize = NSSize(width: targetWidth, height: targetHeight)
  }
}
