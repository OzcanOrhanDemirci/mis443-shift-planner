import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Same opening size as the Windows runner (1480 x 940), shrunk to fit
    // the visible screen of a 13-inch MacBook or a projector, and centred.
    var size = NSSize(width: 1480, height: 940)
    if let visible = (self.screen ?? NSScreen.main)?.visibleFrame {
      size.width = min(size.width, visible.width)
      size.height = min(size.height, visible.height)
    }
    self.setContentSize(size)
    self.minSize = NSSize(width: 800, height: 600)
    self.title = "Vardiya"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
