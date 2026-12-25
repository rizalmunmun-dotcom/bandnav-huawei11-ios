import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var navigator: NavigationEngine

    var body: some View {
        TabView {
            MapNavigationView()
                .tabItem {
                    Label("Peta", systemImage: "map.fill")
                }

            BandPreviewView()
                .tabItem {
                    Label("Band", systemImage: "applewatch.radiowaves.left.and.right")
                }

            SettingsView()
                .tabItem {
                    Label("Setelan", systemImage: "gearshape.fill")
                }
        }
        .task {
            await navigator.refreshPermissions()
        }
    }
}
