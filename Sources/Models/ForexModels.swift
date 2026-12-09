import Foundation
import SwiftUI

enum DataSourceMode: String, CaseIterable, Identifiable, Codable {
    case auto = "Auto (MT5 → Spot → Yahoo)"
    case mt5Only = "MT5 Only"
    case spotOnly = "Spot / TwelveData"

    var id: String { rawValue }
}

enum FeedOrigin: String {
    case mt5Live = "MT5 LIVE"
    case spotLive = "SPOT LIVE"
    case yahooLive = "YAHOO"
    case simulated = "SIM"

    var color: Color {
        switch self {
        case .mt5Live: return Color(red: 0.0, green: 0.90, blue: 0.46)
        case .spotLive: return Color(red: 0.15, green: 0.92, blue: 0.72)
        case .yahooLive: return .cyan
        case .simulated: return .orange
        }
    }
}

enum ForexSymbol: String, CaseIterable, Identifiable, Codable {
    case xauusd = "XAU/USD"
    case btcusd = "BTC/USD"
    case eurusd = "EUR/USD"
    case gbpusd = "GBP/USD"
    case usdjpy = "USD/JPY"
    case audusd = "AUD/USD"
    case gbpjpy = "GBP/JPY"

    var id: String { rawValue }

    var mt5BaseSymbol: String {
        switch self {
        case .xauusd: return "XAUUSD"
        case .btcusd: return "BTCUSD"
        case .eurusd: return "EURUSD"
        case .gbpusd: return "GBPUSD"
        case .usdjpy: return "USDJPY"
        case .audusd: return "AUDUSD"
        case .gbpjpy: return "GBPJPY"
        }
    }

    var binanceSymbol: String? {
        self == .btcusd ? "BTCUSDT" : nil
    }

    var yahooTicker: String {
        switch self {
        case .xauusd: return "GC=F"
        case .btcusd: return "BTC-USD"
        case .eurusd: return "EURUSD=X"
        case .gbpusd: return "GBPUSD=X"
        case .usdjpy: return "USDJPY=X"
        case .audusd: return "AUDUSD=X"
        case .gbpjpy: return "GBPJPY=X"
        }
    }

    var displayName: String {
        switch self {
        case .xauusd: return "Gold Spot"
        case .btcusd: return "Bitcoin"
        case .eurusd: return "Euro / US Dollar"
        case .gbpusd: return "British Pound / USD"
        case .usdjpy: return "US Dollar / Yen"
        case .audusd: return "Australian Dollar / USD"
        case .gbpjpy: return "British Pound / Yen"
        }
    }

    var decimals: Int {
        switch self {
        case .xauusd, .btcusd: return 2
        case .usdjpy, .gbpjpy: return 3
        case .eurusd, .gbpusd, .audusd: return 5
        }
    }

    var pipSize: Double {
        switch self {
        case .xauusd: return 0.10
        case .btcusd: return 1.0
        case .usdjpy, .gbpjpy: return 0.01
        case .eurusd, .gbpusd, .audusd: return 0.0001
        }
    }

    var pipValuePerStandardLot: Double {
        switch self {
        case .xauusd: return 10.0
        case .btcusd: return 1.0
        case .eurusd, .gbpusd, .audusd: return 10.0
        case .usdjpy, .gbpjpy: return 6.70
        }
    }

    var badgeColor: Color {
        switch self {
        case .xauusd: return Color(red: 1.0, green: 0.78, blue: 0.22)
        case .btcusd: return Color(red: 0.98, green: 0.56, blue: 0.16)
        case .eurusd: return Color(red: 0.28, green: 0.65, blue: 1.0)
        case .gbpusd: return Color(red: 0.68, green: 0.45, blue: 1.0)
        case .usdjpy: return Color(red: 0.25, green: 0.85, blue: 0.72)
        case .audusd: return Color(red: 0.35, green: 0.82, blue: 0.48)
        case .gbpjpy: return Color(red: 1.0, green: 0.42, blue: 0.55)
        }
    }

    var baseFallbackPrice: Double {
        switch self {
        case .xauusd: return 2658.40
        case .btcusd: return 97850.00
        case .eurusd: return 1.05420
        case .gbpusd: return 1.27350
        case .usdjpy: return 151.420
        case .audusd: return 0.64280
        case .gbpjpy: return 192.840
        }
    }
}

enum Timeframe: String, CaseIterable, Identifiable {
    case m5 = "M5"
    case m15 = "M15"
    case m30 = "M30"
    case h1 = "H1"
    case h4 = "H4"
    case d1 = "D1"

    var id: String { rawValue }

    var higherTimeframe: Timeframe {
        switch self {
        case .m5, .m15: return .h1
        case .m30, .h1: return .h4
        case .h4, .d1: return .d1
        }
    }

    var twelveDataInterval: String {
        switch self {
        case .m5: return "5min"
        case .m15: return "15min"
        case .m30: return "30min"
        case .h1: return "1h"
        case .h4: return "4h"
        case .d1: return "1day"
        }
    }

    var binanceInterval: String {
        switch self {
        case .m5: return "5m"
        case .m15: return "15m"
        case .m30: return "30m"
        case .h1: return "1h"
        case .h4: return "4h"
        case .d1: return "1d"
        }
    }

    var yahooInterval: String {
        switch self {
        case .m5: return "5m"
        case .m15: return "15m"
        case .m30: return "30m"
        case .h1: return "1h"
        case .h4: return "1h"
        case .d1: return "1d"
        }
    }

    var yahooRange: String {
        switch self {
        case .m5: return "2d"
        case .m15: return "5d"
        case .m30: return "10d"
        case .h1: return "1mo"
        case .h4: return "3mo"
        case .d1: return "1y"
        }
    }

    var secondsPerBar: TimeInterval {
        switch self {
        case .m5: return 300
        case .m15: return 900
        case .m30: return 1800
        case .h1: return 3600
        case .h4: return 14400
        case .d1: return 86400
        }
    }
}

struct Candle: Identifiable, Equatable {
    let id: Int
    let date: Date
    let open: Double
    let high: Double
    let low: Double
    let close: Double
    let volume: Double

    var isBullish: Bool { close >= open }
}

enum SignalBias: String {
    case strongBuy = "STRONG BUY"
    case buy = "BUY"
    case neutral = "NEUTRAL"
    case sell = "SELL"
    case strongSell = "STRONG SELL"

    var khmerLabel: String {
        switch self {
        case .strongBuy: return "ទិញខ្លាំង (Strong Buy)"
        case .buy: return "ទិញ (Buy)"
        case .neutral: return "រង់ចាំ (Neutral)"
        case .sell: return "លក់ (Sell)"
        case .strongSell: return "លក់ខ្លាំង (Strong Sell)"
        }
    }

    var color: Color {
        switch self {
        case .strongBuy: return Color(red: 0.0, green: 0.90, blue: 0.46)
        case .buy: return Color(red: 0.25, green: 0.85, blue: 0.55)
        case .neutral: return Color(red: 0.95, green: 0.72, blue: 0.25)
        case .sell: return Color(red: 1.0, green: 0.42, blue: 0.42)
        case .strongSell: return Color(red: 1.0, green: 0.23, blue: 0.32)
        }
    }
}

struct IndicatorSignalItem: Identifiable {
    let id = UUID()
    let name: String
    let valueText: String
    let bias: SignalBias
}

struct PivotLevels {
    let pivot: Double
    let r1: Double
    let r2: Double
    let s1: Double
    let s2: Double
}

struct TechnicalAnalysisResult {
    let symbol: ForexSymbol
    let timeframe: Timeframe
    let currentPrice: Double
    let changePercent: Double
    let bias: SignalBias
    let confluenceScore: Int
    let rsi14: Double
    let stochK: Double
    let vwap: Double
    let ichimokuBullish: Bool
    let fvgZoneText: String
    let ema9: [Double?]
    let ema21: [Double?]
    let ema50: [Double?]
    let ema200Last: Double?
    let macdLine: Double
    let macdSignal: Double
    let macdHistogram: Double
    let bbUpper: [Double?]
    let bbMiddle: [Double?]
    let bbLower: [Double?]
    let atr14: Double
    let supertrendBullish: Bool
    let supertrendValue: Double
    let marketStructure: String
    let pivots: PivotLevels
    let entryPrice: Double
    let stopLoss: Double
    let takeProfit1: Double
    let takeProfit2: Double
    let indicatorBreakdown: [IndicatorSignalItem]
    let reasons: [String]
}

struct TickerQuote: Identifiable {
    var id: String { symbol.rawValue }
    let symbol: ForexSymbol
    let price: Double
    let changePercent: Double
    let bias: SignalBias
    let confluenceScore: Int
    let rsi14: Double
    let origin: FeedOrigin
}
