import SwiftUI

@main
struct ByteSortApp: App {
    @StateObject private var library = PhotoLibraryViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
        }
    }
}
