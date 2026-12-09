import Foundation

struct MarketFetchResult {
    let candles: [Candle]
    let isLive: Bool
    let previousClose: Double?
}

final class MarketDataService {
    static let shared = MarketDataService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func fetchCandles(for symbol: ForexSymbol, timeframe: Timeframe) async -> MarketFetchResult {
        let encodedTicker = symbol.yahooTicker.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol.yahooTicker
        let urlString = "https://query1.finance.yahoo.com/v8/finance/chart/\(encodedTicker)?interval=\(timeframe.yahooInterval)&range=\(timeframe.yahooRange)"

        if let url = URL(string: urlString) {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                    if let parsed = parseYahooChart(data: data, resample4H: timeframe == .h4) {
                        return parsed
                    }
                }
            } catch {
                // Fall back to simulated candles seamlessly
            }
        }

        return MarketFetchResult(
            candles: generateFallbackCandles(for: symbol, timeframe: timeframe, count: 140),
            isLive: false,
            previousClose: nil
        )
    }

    private func parseYahooChart(data: Data, resample4H: Bool) -> MarketFetchResult? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let chart = root["chart"] as? [String: Any],
              let results = chart["result"] as? [[String: Any]],
              let first = results.first,
              let timestamps = first["timestamp"] as? [Double],
              let indicators = first["indicators"] as? [String: Any],
              let quotes = indicators["quote"] as? [[String: Any]],
              let quote = quotes.first else {
            return nil
        }

        let meta = first["meta"] as? [String: Any]
        let prevClose = (meta?["chartPreviousClose"] as? Double) ?? (meta?["previousClose"] as? Double)

        let opens = quote["open"] as? [Double?] ?? []
        let highs = quote["high"] as? [Double?] ?? []
        let lows = quote["low"] as? [Double?] ?? []
        let closes = quote["close"] as? [Double?] ?? []
        let volumes = quote["volume"] as? [Double?] ?? []

        var rawCandles: [Candle] = []
        rawCandles.reserveCapacity(timestamps.count)

        for i in 0..<timestamps.count {
            guard i < opens.count, i < highs.count, i < lows.count, i < closes.count,
                  let o = opens[i], let h = highs[i], let l = lows[i], let c = closes[i],
                  o > 0, h > 0, l > 0, c > 0 else {
                continue
            }
            let v = (i < volumes.count ? volumes[i] : nil) ?? 0
            rawCandles.append(
                Candle(
                    id: rawCandles.count,
                    date: Date(timeIntervalSince1970: timestamps[i]),
                    open: o,
                    high: h,
                    low: l,
                    close: c,
                    volume: v
                )
            )
        }

        guard rawCandles.count >= 20 else { return nil }

        let finalCandles = resample4H ? resampleTo4H(rawCandles) : rawCandles
        return MarketFetchResult(candles: Array(finalCandles.suffix(180)), isLive: true, previousClose: prevClose)
    }

    private func resampleTo4H(_ candles: [Candle]) -> [Candle] {
        var result: [Candle] = []
        var bucket: [Candle] = []

        for candle in candles {
            bucket.append(candle)
            if bucket.count == 4 {
                if let first = bucket.first, let last = bucket.last {
                    let hi = bucket.map(\.high).max() ?? first.high
                    let lo = bucket.map(\.low).min() ?? first.low
                    let vol = bucket.reduce(0) { $0 + $1.volume }
                    result.append(Candle(id: result.count, date: first.date, open: first.open, high: hi, low: lo, close: last.close, volume: vol))
                }
                bucket.removeAll(keepingCapacity: true)
            }
        }
        if let first = bucket.first, let last = bucket.last {
            let hi = bucket.map(\.high).max() ?? first.high
            let lo = bucket.map(\.low).min() ?? first.low
            let vol = bucket.reduce(0) { $0 + $1.volume }
            result.append(Candle(id: result.count, date: first.date, open: first.open, high: hi, low: lo, close: last.close, volume: vol))
        }
        return result
    }

    private func generateFallbackCandles(for symbol: ForexSymbol, timeframe: Timeframe, count: Int) -> [Candle] {
        var candles: [Candle] = []
        var price = symbol.baseFallbackPrice
        let volatility = symbol.pipSize * (symbol == .btcusd ? 220 : (symbol == .xauusd ? 28 : 14))
        let now = Date()

        // Seeded pseudo-random walk so chart looks realistic and structured
        var seed: UInt64 = UInt64(abs(symbol.rawValue.hashValue)) &+ UInt64(abs(timeframe.rawValue.hashValue))
        func nextUnit() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let val = Double((seed >> 33) & 0xFFFF) / 65535.0
            return val * 2.0 - 1.0
        }

        for i in 0..<count {
            let idx = count - 1 - i
            let date = now.addingTimeInterval(-Double(idx) * timeframe.secondsPerBar)
            let wave = sin(Double(i) / 14.0) * volatility * 0.45
            let delta = nextUnit() * volatility + wave * 0.25
            let open = price
            let close = max(symbol.pipSize, open + delta)
            let wickUp = abs(nextUnit()) * volatility * 0.65
            let wickDown = abs(nextUnit()) * volatility * 0.65
            let high = max(open, close) + wickUp
            let low = max(symbol.pipSize, min(open, close) - wickDown)
            let vol = 1000.0 + abs(nextUnit()) * 4500.0

            candles.append(Candle(id: i, date: date, open: open, high: high, low: low, close: close, volume: vol))
            price = close
        }
        return candles
    }
}
