import SwiftUI

@main
struct BandNavApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var navigator = NavigationEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(navigator)
                .onOpenURL { url in
                    Task {
                        await navigator.handleIncomingURL(url)
                    }
                }
        }
    }
}
