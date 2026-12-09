import UIKit
import Capacitor

/// Bridge view controller for FastTock. Registers the app-local
/// FastTockBridgePlugin plugin before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(FastTockBridgePlugin())
    }
}
