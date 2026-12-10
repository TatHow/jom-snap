import UIKit
import SwiftUI

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let config = UISceneConfiguration(name: "TV", sessionRole: connectingSceneSession.role)
            config.delegateClass = ExternalSceneDelegate.self
            return config
        }
        let config = UISceneConfiguration(name: "Phone", sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationLock.mask
    }
}

/// TV mode is always landscape. Tabletop mode (the game on the phone's own screen, e.g. iPhone Duo's front
/// screen with the back cameras) can also be played upright, following the setting.
enum OrientationLock {
    static var mask: UIInterfaceOrientationMask {
        let s = GameEngine.shared.settings
        guard s.tabletop else { return .landscape }
        switch s.tabletopOrientation {
        case .auto: return .allButUpsideDown
        case .portrait: return .portrait
        case .landscape: return .landscape
        }
    }

    /// Re-applies the mask after tabletop mode or the setting changes, rotating the screen if needed.
    static func refresh() {
        let mask = self.mask
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            where scene.session.role == .windowApplication {
            scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            if mask != .allButUpsideDown {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            }
        }
    }
}

final class FullScreenHostingController<Content: View>: UIHostingController<Content> {
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { OrientationLock.mask }
}

/// The phone: the game itself, or host controls while the TV shows the game.
@objc(JomSnapSceneDelegate)
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = FullScreenHostingController(rootView: PhoneRootView(engine: GameEngine.shared))
        window.makeKeyAndVisible()
        self.window = window
        GameEngine.shared.boot()
    }
}

/// The TV over AirPlay Screen Mirroring: a full-screen game view of its own, at the TV's own size and shape.
/// Declared in Info.plist (UIWindowSceneSessionRoleExternalDisplayNonInteractive) so iOS hands the app a separate
/// TV scene instead of mirroring the phone. Note: apps built with the iOS 27 SDK must also call
/// registerSceneAccessory(.externalNonInteractive(...)); add that once GitHub's runners have Xcode 27.
@objc(JomSnapExternalSceneDelegate)
final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        // Use the TV's best mode, and keep the picture inside the TV's overscan by shrinking the window's
        // bounds rather than resampling the whole frame (the default), which softens text.
        let screen = windowScene.screen
        if let best = screen.preferredMode ?? screen.availableModes.max(by: { $0.size.width * $0.size.height < $1.size.width * $1.size.height }),
           screen.currentMode != best {
            screen.currentMode = best
        }
        screen.overscanCompensation = .insetBounds
        NSLog("JomSnap TV: mode %@ of %@, native %@ at scale %.1f, overscan insets %@",
              NSCoder.string(for: screen.currentMode?.size ?? .zero),
              screen.availableModes.map { NSCoder.string(for: $0.size) }.joined(separator: ", "),
              NSCoder.string(for: screen.nativeBounds.size), screen.scale,
              NSCoder.string(for: screen.overscanCompensationInsets))
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = FullScreenHostingController(rootView: GameScreenView(engine: GameEngine.shared, isTV: true))
        window.isHidden = false
        self.window = window
        GameEngine.shared.tvConnected = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
        GameEngine.shared.tvConnected = false
    }
}
