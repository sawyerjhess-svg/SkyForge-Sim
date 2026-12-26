// SKYFORGE — Apache-2.0
import SwiftUI
import SFUI
#if os(iOS)
import UIKit

/// Lets a flight steered by tilt hold the screen in landscape.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        FlightOrientationLock.mask
    }
}
#endif

@main
struct SkyforgeApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif

    var body: some Scene {
        WindowGroup {
            SkyforgeRootView()
        }
    }
}
