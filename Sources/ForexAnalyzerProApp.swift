import SwiftUI

@main
struct ForexAnalyzerProApp: App {
    @StateObject private var store = MarketStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
