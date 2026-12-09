import Foundation
import Combine

@MainActor
final class MarketStore: ObservableObject {
    @Published var selectedSymbol: ForexSymbol = .xauusd
    @Published var selectedTimeframe: Timeframe = .m15
    @Published var candles: [Candle] = []
    @Published var analysis: TechnicalAnalysisResult?
    @Published var htfBias: SignalBias?
    @Published var aiReviewText: String = ""
    @Published var isLoadingAI: Bool = false
    @Published var scannerQuotes: [TickerQuote] = []
    @Published var isLoading: Bool = false
    @Published var isScanningAll: Bool = false
    @Published var feedOrigin: FeedOrigin = .simulated
    @Published var lastUpdated: Date = Date()

    // Chart Overlay Toggles
    @Published var showEMA: Bool = true
    @Published var showBollinger: Bool = false
    @Published var showLevels: Bool = true

    // MT5 Bridge, TwelveData & Groq AI Settings
    @Published var mt5ServerURL: String
    @Published var mt5ApiKey: String
    @Published var mt5SymbolSuffix: String
    @Published var twelveDataKey: String
    @Published var sourceMode: DataSourceMode
    @Published var groqApiKey: String

    private var timerCancellable: AnyCancellable?

    init() {
        self.mt5ServerURL = UserDefaults.standard.string(forKey: "mt5ServerURL") ?? ""
        self.mt5ApiKey = UserDefaults.standard.string(forKey: "mt5ApiKey") ?? ""
        self.mt5SymbolSuffix = UserDefaults.standard.string(forKey: "mt5SymbolSuffix") ?? "m"
        self.twelveDataKey = UserDefaults.standard.string(forKey: "twelveDataKey") ?? ""
        self.groqApiKey = UserDefaults.standard.string(forKey: "groqApiKey") ?? ""
        let savedMode = UserDefaults.standard.string(forKey: "sourceMode") ?? DataSourceMode.auto.rawValue
        self.sourceMode = DataSourceMode(rawValue: savedMode) ?? .auto

        Task {
            await refreshActiveSymbol()
            await scanAllPairs()
        }
        timerCancellable = Timer.publish(every: 15, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                Task {
                    await self.refreshActiveSymbol()
                }
            }
    }

    var currentMT5Config: MT5ConnectionConfig {
        MT5ConnectionConfig(
            serverURL: mt5ServerURL,
            apiKey: mt5ApiKey,
            symbolSuffix: mt5SymbolSuffix,
            twelveDataKey: twelveDataKey,
            mode: sourceMode
        )
    }

    func saveMT5Settings(url: String, apiKey: String, suffix: String, twelveDataKey: String, mode: DataSourceMode, groqKey: String) {
        self.mt5ServerURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        self.mt5ApiKey = apiKey
        self.mt5SymbolSuffix = suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        self.twelveDataKey = twelveDataKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.sourceMode = mode
        self.groqApiKey = groqKey.trimmingCharacters(in: .whitespacesAndNewlines)

        UserDefaults.standard.set(self.mt5ServerURL, forKey: "mt5ServerURL")
        UserDefaults.standard.set(self.mt5ApiKey, forKey: "mt5ApiKey")
        UserDefaults.standard.set(self.mt5SymbolSuffix, forKey: "mt5SymbolSuffix")
        UserDefaults.standard.set(self.twelveDataKey, forKey: "twelveDataKey")
        UserDefaults.standard.set(self.sourceMode.rawValue, forKey: "sourceMode")
        UserDefaults.standard.set(self.groqApiKey, forKey: "groqApiKey")

        Task {
            await refreshActiveSymbol()
            await scanAllPairs()
        }
    }

    func select(symbol: ForexSymbol) {
        guard selectedSymbol != symbol else { return }
        selectedSymbol = symbol
        aiReviewText = ""
        Task { await refreshActiveSymbol() }
    }

    func select(timeframe: Timeframe) {
        guard selectedTimeframe != timeframe else { return }
        selectedTimeframe = timeframe
        aiReviewText = ""
        Task {
            await refreshActiveSymbol()
            await scanAllPairs()
        }
    }

    func refreshActiveSymbol() async {
        isLoading = true
        let sym = selectedSymbol
        let tf = selectedTimeframe
        let htf = tf.higherTimeframe
        let cfg = currentMT5Config

        async let primaryFetch = MarketDataService.shared.fetchCandles(for: sym, timeframe: tf, mt5Config: cfg)
        async let htfFetch = MarketDataService.shared.fetchCandles(for: sym, timeframe: htf, mt5Config: cfg)

        let result = await primaryFetch
        let htfResult = await htfFetch

        let computed = TechnicalAnalysisEngine.shared.analyze(
            candles: result.candles,
            symbol: sym,
            timeframe: tf,
            previousClose: result.previousClose
        )
        let htfComputed = TechnicalAnalysisEngine.shared.analyze(
            candles: htfResult.candles,
            symbol: sym,
            timeframe: htf,
            previousClose: htfResult.previousClose
        )

        self.candles = result.candles
        self.analysis = computed
        self.htfBias = htfComputed.bias
        self.feedOrigin = result.origin
        self.lastUpdated = Date()
        self.isLoading = false

        if aiReviewText.isEmpty {
            await runAIReview()
        }

        let quote = TickerQuote(
            symbol: sym,
            price: computed.currentPrice,
            changePercent: computed.changePercent,
            bias: computed.bias,
            confluenceScore: computed.confluenceScore,
            rsi14: computed.rsi14,
            origin: result.origin
        )
        if let idx = scannerQuotes.firstIndex(where: { $0.symbol == sym }) {
            scannerQuotes[idx] = quote
        } else {
            scannerQuotes.append(quote)
        }
    }

    func runAIReview() async {
        guard let currentAnalysis = analysis else { return }
        isLoadingAI = true
        let review = await GroqAIService.shared.analyzeSetup(
            result: currentAnalysis,
            htfBias: htfBias,
            apiKey: groqApiKey
        )
        self.aiReviewText = review
        self.isLoadingAI = false
    }

    func scanAllPairs() async {
        isScanningAll = true
        let tf = selectedTimeframe
        let cfg = currentMT5Config
        var results: [TickerQuote] = []

        await withTaskGroup(of: TickerQuote.self) { group in
            for sym in ForexSymbol.allCases {
                group.addTask {
                    let fetched = await MarketDataService.shared.fetchCandles(for: sym, timeframe: tf, mt5Config: cfg)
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
                        origin: fetched.origin
                    )
                }
            }
            for await item in group {
                results.append(item)
            }
        }

        self.scannerQuotes = results.sorted { $0.confluenceScore > $1.confluenceScore }
        self.isScanningAll = false
    }
}
