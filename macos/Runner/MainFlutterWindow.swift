import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Configure fixed dual-screen window dimensions matching iPhone Duo proportions (two 1:1.96 panes)
    configureWindowSize()

    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
  }

  /// Sets fixed dual-pane window dimensions (880 x 860, two 439 x 860 panes) without resizing.
  private func configureWindowSize() {
    var targetWidth: CGFloat = 880
    var targetHeight: CGFloat = 860

    // Detect active display dimensions
    let screen = NSScreen.main ?? NSScreen.screens.first
    let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

    // Ensure window never exceeds available screen bounds (excluding Dock and Menu bar)
    let maxAllowedWidth = visibleFrame.width - 40
    let maxAllowedHeight = visibleFrame.height - 40
    if targetWidth > maxAllowedWidth {
      targetWidth = max(860, maxAllowedWidth)
    }
    if targetHeight > maxAllowedHeight {
      targetHeight = max(700, maxAllowedHeight)
    }

    // Center window on screen
    let originX = visibleFrame.midX - (targetWidth / 2)
    let originY = visibleFrame.midY - (targetHeight / 2)
    self.setFrame(NSRect(x: originX, y: originY, width: targetWidth, height: targetHeight), display: true)

    // Lock window to fixed size without user stretching/resizing
    self.styleMask.remove(.resizable)
    let fixedSize = NSSize(width: targetWidth, height: targetHeight)
    self.minSize = fixedSize
    self.maxSize = fixedSize
  }
}
