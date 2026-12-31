import SwiftUI

@main
struct ZyroOGApp: App {
    @StateObject private var lib = Library()
    var body: some Scene {
        WindowGroup {
            TabView {
                CatalogView().tabItem { Label("Builds", systemImage: "square.stack.3d.up.fill") }
                LibraryView().tabItem { Label("Library", systemImage: "bolt.fill") }
                SetupView().tabItem { Label("Setup", systemImage: "slider.horizontal.3") }
            }
            .environmentObject(lib)
            .preferredColorScheme(.dark)
            .tint(Color(red: 0.42, green: 0.51, blue: 1.0))
        }
    }
}
