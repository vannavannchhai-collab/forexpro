import SwiftUI

struct ContentView: View {
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            MarketDashboardView()
                .tabItem {
                    Label("Chart", systemImage: "chart.xyaxis.line")
                }
                .tag(0)

            SignalScannerView()
                .tabItem {
                    Label("Scanner", systemImage: "dot.radiowaves.left.and.right")
                }
                .tag(1)

            RiskCalculatorView()
                .tabItem {
                    Label("Calculator", systemImage: "function")
                }
                .tag(2)

            SessionsAndNewsView()
                .tabItem {
                    Label("Sessions", systemImage: "clock.badge.checkmark")
                }
                .tag(3)
        }
        .accentColor(.cyan)
    }
}
