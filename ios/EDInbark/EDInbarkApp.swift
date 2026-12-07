import SwiftUI

@main
struct EDInbarkApp: App {
    @State private var settings = AppSettings()
    @State private var player = Player()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(settings)
                .environment(player)
        }
    }
}
