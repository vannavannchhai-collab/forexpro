import Foundation

struct MarketFetchResult {
    let candles: [Candle]
    let origin: FeedOrigin
    let previousClose: Double?
}

struct MT5ConnectionConfig {
    let serverURL: String
    let apiKey: String
    let symbolSuffix: String
    let twelveDataKey: String
    let mode: DataSourceMode
}

final class MarketDataService {
    static let shared = MarketDataService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func fetchCandles(
        for symbol: ForexSymbol,
        timeframe: Timeframe,
        mt5Config: MT5ConnectionConfig
    ) async -> MarketFetchResult {
        let trimmedURL = mt5Config.serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let tdKey = mt5Config.twelveDataKey.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. MT5 Bridge (if configured and not spotOnly)
        if mt5Config.mode != .spotOnly, !trimmedURL.isEmpty {
            if let mt5Result = await fetchFromMT5(
                symbol: symbol,
                timeframe: timeframe,
                baseURL: trimmedURL,
                apiKey: mt5Config.apiKey,
                suffix: mt5Config.symbolSuffix
            ) {
                return mt5Result
            }
            if mt5Config.mode == .mt5Only {
                return MarketFetchResult(
                    candles: generateFallbackCandles(for: symbol, timeframe: timeframe, count: 140),
                    origin: .simulated,
                    previousClose: nil
                )
            }
        }

        // 2. Real Spot Data: Binance (BTC/USD, no key needed) & TwelveData (XAU/USD + Forex)
        if let binanceSym = symbol.binanceSymbol {
            if let btcResult = await fetchFromBinance(binanceSymbol: binanceSym, timeframe: timeframe) {
                return btcResult
            }
        }

        if !tdKey.isEmpty {
            if let tdResult = await fetchFromTwelveData(symbol: symbol, timeframe: timeframe, apiKey: tdKey) {
                return tdResult
            }
        }

        // 3. Yahoo Finance Fallback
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
                // Fall back to simulated candles
            }
        }

        return MarketFetchResult(
            candles: generateFallbackCandles(for: symbol, timeframe: timeframe, count: 140),
            origin: .simulated,
            previousClose: nil
        )
    }

    func testMT5Connection(serverURL: String, apiKey: String) async -> (ok: Bool, message: String) {
        let cleanBase = serverURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/health") else {
            return (false, "Invalid Server URL")
        }
        var req = URLRequest(url: url)
        if !apiKey.isEmpty {
            req.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        }
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return (false, "No HTTP response")
            }
            if http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let broker = json["broker"] as? String ?? "MT5"
                let server = json["server"] as? String ?? ""
                return (true, "Connected: \(broker) (\(server))")
            }
            return (false, "HTTP \(http.statusCode)")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    // MARK: - Binance Real Spot Klines (Free, No Key)

    private func fetchFromBinance(binanceSymbol: String, timeframe: Timeframe) async -> MarketFetchResult? {
        let urlStr = "https://api.binance.com/api/v3/klines?symbol=\(binanceSymbol)&interval=\(timeframe.binanceInterval)&limit=180"
        guard let url = URL(string: urlStr) else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let rows = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else {
                return nil
            }
            var candles: [Candle] = []
            candles.reserveCapacity(rows.count)
            for r in rows {
                guard r.count >= 6,
                      let tsMs = r[0] as? Double,
                      let oStr = r[1] as? String, let o = Double(oStr),
                      let hStr = r[2] as? String, let h = Double(hStr),
                      let lStr = r[3] as? String, let l = Double(lStr),
                      let cStr = r[4] as? String, let c = Double(cStr),
                      let vStr = r[5] as? String, let v = Double(vStr) else {
                    continue
                }
                candles.append(Candle(id: candles.count, date: Date(timeIntervalSince1970: tsMs / 1000.0), open: o, high: h, low: l, close: c, volume: v))
            }
            guard candles.count >= 20 else { return nil }
            return MarketFetchResult(candles: candles, origin: .spotLive, previousClose: candles.first?.open)
        } catch {
            return nil
        }
    }

    // MARK: - TwelveData Real Spot XAU/USD & Forex

    private func fetchFromTwelveData(symbol: ForexSymbol, timeframe: Timeframe, apiKey: String) async -> MarketFetchResult? {
        guard var comp = URLComponents(string: "https://api.twelvedata.com/time_series") else { return nil }
        comp.queryItems = [
            URLQueryItem(name: "symbol", value: symbol.rawValue),
            URLQueryItem(name: "interval", value: timeframe.twelveDataInterval),
            URLQueryItem(name: "outputsize", value: "180"),
            URLQueryItem(name: "apikey", value: apiKey)
        ]
        guard let url = comp.url else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let values = root["values"] as? [[String: Any]] else {
                return nil
            }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = timeframe == .d1 ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm:ss"

            var candles: [Candle] = []
            for item in values.reversed() {
                guard let dtStr = item["datetime"] as? String,
                      let oStr = item["open"] as? String, let o = Double(oStr),
                      let hStr = item["high"] as? String, let h = Double(hStr),
                      let lStr = item["low"] as? String, let l = Double(lStr),
                      let cStr = item["close"] as? String, let c = Double(cStr) else {
                    continue
                }
                let date = formatter.date(from: dtStr) ?? Date()
                let vol = Double((item["volume"] as? String) ?? "0") ?? 0
                candles.append(Candle(id: candles.count, date: date, open: o, high: h, low: l, close: c, volume: vol))
            }
            guard candles.count >= 20 else { return nil }
            return MarketFetchResult(candles: candles, origin: .spotLive, previousClose: candles.first?.open)
        } catch {
            return nil
        }
    }

    // MARK: - MT5 Bridge

    private func fetchFromMT5(
        symbol: ForexSymbol,
        timeframe: Timeframe,
        baseURL: String,
        apiKey: String,
        suffix: String
    ) async -> MarketFetchResult? {
        let cleanBase = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let mt5Symbol = symbol.mt5BaseSymbol + suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: "\(cleanBase)/candles") else { return nil }
        components.queryItems = [
            URLQueryItem(name: "symbol", value: mt5Symbol),
            URLQueryItem(name: "timeframe", value: timeframe.rawValue),
            URLQueryItem(name: "count", value: "180")
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        if !apiKey.isEmpty {
            request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawCandles = root["candles"] as? [[String: Any]] else {
                return nil
            }

            var candles: [Candle] = []
            candles.reserveCapacity(rawCandles.count)
            for item in rawCandles {
                guard let t = item["time"] as? Double,
                      let o = item["open"] as? Double,
                      let h = item["high"] as? Double,
                      let l = item["low"] as? Double,
                      let c = item["close"] as? Double else {
                    continue
                }
                let v = item["volume"] as? Double ?? 0
                candles.append(
                    Candle(
                        id: candles.count,
                        date: Date(timeIntervalSince1970: t),
                        open: o,
                        high: h,
                        low: l,
                        close: c,
                        volume: v
                    )
                )
            }
            guard candles.count >= 20 else { return nil }
            return MarketFetchResult(candles: candles, origin: .mt5Live, previousClose: candles.first?.open)
        } catch {
            return nil
        }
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
        return MarketFetchResult(candles: Array(finalCandles.suffix(180)), origin: .yahooLive, previousClose: prevClose)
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
