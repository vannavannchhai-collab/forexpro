import Foundation
import Combine

@MainActor
final class MarketStore: ObservableObject {
    @Published var selectedSymbol: ForexSymbol = .xauusd
    @Published var selectedTimeframe: Timeframe = .m15
    @Published var candles: [Candle] = []
    @Published var analysis: TechnicalAnalysisResult?
    @Published var scannerQuotes: [TickerQuote] = []
    @Published var isLoading: Bool = false
    @Published var isScanningAll: Bool = false
    @Published var isLiveFeed: Bool = false
    @Published var lastUpdated: Date = Date()

    // Chart Overlay Toggles
    @Published var showEMA: Bool = true
    @Published var showBollinger: Bool = false
    @Published var showLevels: Bool = true

    private var timerCancellable: AnyCancellable?

    init() {
        Task {
            await refreshActiveSymbol()
            await scanAllPairs()
        }
        // Auto-refresh every 30 seconds
        timerCancellable = Timer.publish(every: 30, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                Task {
                    await self.refreshActiveSymbol()
                }
            }
    }

    func select(symbol: ForexSymbol) {
        guard selectedSymbol != symbol else { return }
        selectedSymbol = symbol
        Task { await refreshActiveSymbol() }
    }

    func select(timeframe: Timeframe) {
        guard selectedTimeframe != timeframe else { return }
        selectedTimeframe = timeframe
        Task {
            await refreshActiveSymbol()
            await scanAllPairs()
        }
    }

    func refreshActiveSymbol() async {
        isLoading = true
        let result = await MarketDataService.shared.fetchCandles(for: selectedSymbol, timeframe: selectedTimeframe)
        let computed = TechnicalAnalysisEngine.shared.analyze(
            candles: result.candles,
            symbol: selectedSymbol,
            timeframe: selectedTimeframe,
            previousClose: result.previousClose
        )
        self.candles = result.candles
        self.analysis = computed
        self.isLiveFeed = result.isLive
        self.lastUpdated = Date()
        self.isLoading = false

        // Update matching item in scannerQuotes
        let quote = TickerQuote(
            symbol: selectedSymbol,
            price: computed.currentPrice,
            changePercent: computed.changePercent,
            bias: computed.bias,
            confluenceScore: computed.confluenceScore,
            rsi14: computed.rsi14,
            isLive: result.isLive
        )
        if let idx = scannerQuotes.firstIndex(where: { $0.symbol == selectedSymbol }) {
            scannerQuotes[idx] = quote
        } else {
            scannerQuotes.append(quote)
        }
    }

    func scanAllPairs() async {
        isScanningAll = true
        let tf = selectedTimeframe
        var results: [TickerQuote] = []

        await withTaskGroup(of: TickerQuote.self) { group in
            for sym in ForexSymbol.allCases {
                group.addTask {
                    let fetched = await MarketDataService.shared.fetchCandles(for: sym, timeframe: tf)
                    let analyzed = TechnicalAnalysisEngine.shared.analyze(
                        candles: fetched.candles,
                        symbol: sym,
                        timeframe: tf,
                        previousClose: fetched.previousClose
                    )
                    return TickerQuote(
                        symbol: sym,
                        price: analyzed.currentPrice,
                        changePercent: analyzed.changePercent,
                        bias: analyzed.bias,
                        confluenceScore: analyzed.confluenceScore,
                        rsi14: analyzed.rsi14,
                        isLive: fetched.isLive
                    )
                }
            }
            for await item in group {
                results.append(item)
            }
        }

        // Sort by highest confluence score first
        self.scannerQuotes = results.sorted { $0.confluenceScore > $1.confluenceScore }
        self.isScanningAll = false
    }
}
