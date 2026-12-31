
import SwiftUI

@main
struct ZyroOGApp: App {
    @StateObject private var lib = Library()
    @StateObject private var staffAccess = StaffAccess()

    var body: some Scene {
        WindowGroup {
            TabView {
                CatalogView()
                    .tabItem {
                        Label("Builds", systemImage: "square.stack.3d.up.fill")
                    }

                LibraryView()
                    .tabItem {
                        Label("Library", systemImage: "bolt.fill")
                    }

                SetupView()
                    .tabItem {
                        Label("Setup", systemImage: "slider.horizontal.3")
                    }

                AccountView()
                    .tabItem {
                        Label("Account", systemImage: "person.crop.circle")
                    }

                Group {
                    if staffAccess.isAuthorizedStaff {
                        StaffDashboardView()
                    } else {
                        LockedStaffView()
                    }
                }
                .tabItem {
                    Label("Staff", systemImage: "shield.lefthalf.filled")
                }
            }
            .environmentObject(lib)
            .environmentObject(staffAccess)
            .preferredColorScheme(.dark)
            .tint(Color(red: 0.0, green: 0.78, blue: 1.0))
        }
    }
}
