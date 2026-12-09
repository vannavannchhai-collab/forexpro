import Foundation

final class TechnicalAnalysisEngine {
    static let shared = TechnicalAnalysisEngine()
    private init() {}

    func analyze(
        candles: [Candle],
        symbol: ForexSymbol,
        timeframe: Timeframe,
        previousClose: Double? = nil
    ) -> TechnicalAnalysisResult {
        let closes = candles.map(\.close)
        let lastClose = closes.last ?? symbol.baseFallbackPrice
        let referenceClose = previousClose ?? (candles.first?.open ?? lastClose)
        let changePct = referenceClose > 0 ? ((lastClose - referenceClose) / referenceClose) * 100.0 : 0.0

        let ema9 = calculateEMA(values: closes, period: 9)
        let ema21 = calculateEMA(values: closes, period: 21)
        let ema50 = calculateEMA(values: closes, period: 50)
        let ema200 = calculateEMA(values: closes, period: 200)

        let rsi14 = calculateRSI(values: closes, period: 14)
        let macd = calculateMACD(values: closes)
        let bb = calculateBollingerBands(values: closes, period: 20, multiplier: 2.0)
        let atr14 = calculateATR(candles: candles, period: 14)
        let supertrend = calculateSupertrend(candles: candles, period: 10, multiplier: 3.0)
        let pivots = calculatePivots(candles: candles)
        let structure = detectMarketStructure(candles: candles)

        // 7-Indicator Confluence Scoring (-7 to +7 mapped to 0..100%)
        var scoreSum = 0
        var breakdown: [IndicatorSignalItem] = []
        var reasons: [String] = []

        // 1. EMA Trend Alignment (9 vs 21 vs 50)
        let e9Val = (ema9.last ?? nil) ?? lastClose
        let e21Val = (ema21.last ?? nil) ?? lastClose
        let e50Val = (ema50.last ?? nil) ?? lastClose

        let emaBias: SignalBias
        if e9Val > e21Val && e21Val > e50Val {
            scoreSum += 2
            emaBias = .strongBuy
            reasons.append("EMA 9 > 21 > 50 Bullish Alignment")
        } else if e9Val > e21Val {
            scoreSum += 1
            emaBias = .buy
            reasons.append("EMA 9 crossed above EMA 21")
        } else if e9Val < e21Val && e21Val < e50Val {
            scoreSum -= 2
            emaBias = .strongSell
            reasons.append("EMA 9 < 21 < 50 Bearish Alignment")
        } else if e9Val < e21Val {
            scoreSum -= 1
            emaBias = .sell
            reasons.append("EMA 9 crossed below EMA 21")
        } else {
            emaBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "EMA 9/21/50",
            valueText: formatPrice(e21Val, decimals: symbol.decimals),
            bias: emaBias
        ))

        // 2. RSI (14)
        let rsiBias: SignalBias
        if rsi14 <= 30 {
            scoreSum += 2
            rsiBias = .strongBuy
            reasons.append("RSI Oversold (\(String(format: "%.1f", rsi14)))")
        } else if rsi14 >= 70 {
            scoreSum -= 2
            rsiBias = .strongSell
            reasons.append("RSI Overbought (\(String(format: "%.1f", rsi14)))")
        } else if rsi14 > 54 {
            scoreSum += 1
            rsiBias = .buy
        } else if rsi14 < 46 {
            scoreSum -= 1
            rsiBias = .sell
        } else {
            rsiBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "RSI (14)",
            valueText: String(format: "%.1f", rsi14),
            bias: rsiBias
        ))

        // 3. MACD (12, 26, 9)
        let macdBias: SignalBias
        if macd.line > macd.signal && macd.histogram > 0 {
            scoreSum += 1
            macdBias = .buy
            reasons.append("MACD Bullish Momentum")
        } else if macd.line < macd.signal && macd.histogram < 0 {
            scoreSum -= 1
            macdBias = .sell
            reasons.append("MACD Bearish Momentum")
        } else {
            macdBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "MACD (12,26,9)",
            valueText: String(format: "%+.4f", macd.histogram),
            bias: macdBias
        ))

        // 4. Supertrend (10, 3.0)
        let stBias: SignalBias = supertrend.isBullish ? .buy : .sell
        if supertrend.isBullish {
            scoreSum += 2
            reasons.append("Supertrend Bullish Support")
        } else {
            scoreSum -= 2
            reasons.append("Supertrend Bearish Resistance")
        }
        breakdown.append(IndicatorSignalItem(
            name: "Supertrend",
            valueText: formatPrice(supertrend.value, decimals: symbol.decimals),
            bias: stBias
        ))

        // 5. Bollinger Bands (20, 2.0)
        let upper = bb.upper.last ?? nil
        let lower = bb.lower.last ?? nil
        let mid = bb.middle.last ?? nil
        let bbBias: SignalBias
        if let l = lower, lastClose <= l {
            scoreSum += 1
            bbBias = .buy
            reasons.append("Price at Lower Bollinger Band")
        } else if let u = upper, lastClose >= u {
            scoreSum -= 1
            bbBias = .sell
            reasons.append("Price at Upper Bollinger Band")
        } else if let m = mid, lastClose > m {
            bbBias = .buy
        } else if let m = mid, lastClose < m {
            bbBias = .sell
        } else {
            bbBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "Bollinger (20,2)",
            valueText: formatPrice(mid ?? lastClose, decimals: symbol.decimals),
            bias: bbBias
        ))

        // 6. Pivot Point Position
        let pivotBias: SignalBias
        if lastClose > pivots.pivot {
            scoreSum += 1
            pivotBias = .buy
        } else if lastClose < pivots.pivot {
            scoreSum -= 1
            pivotBias = .sell
        } else {
            pivotBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "Daily Pivot",
            valueText: formatPrice(pivots.pivot, decimals: symbol.decimals),
            bias: pivotBias
        ))

        // 7. SMC Market Structure
        let smcBias: SignalBias
        if structure.contains("Bullish") {
            scoreSum += 1
            smcBias = .buy
            reasons.append("SMC: \(structure)")
        } else if structure.contains("Bearish") {
            scoreSum -= 1
            smcBias = .sell
            reasons.append("SMC: \(structure)")
        } else {
            smcBias = .neutral
        }
        breakdown.append(IndicatorSignalItem(
            name: "SMC Structure",
            valueText: structure,
            bias: smcBias
        ))

        let maxAbs = 10.0
        let normalized = Int(min(98.0, max(12.0, ((Double(abs(scoreSum)) / maxAbs) * 75.0) + 23.0)))

        let finalBias: SignalBias
        if scoreSum >= 5 {
            finalBias = .strongBuy
        } else if scoreSum >= 2 {
            finalBias = .buy
        } else if scoreSum <= -5 {
            finalBias = .strongSell
        } else if scoreSum <= -2 {
            finalBias = .sell
        } else {
            finalBias = .neutral
        }

        // Sniper ATR-based SL & TP calculation (1.65x ATR SL, 1:1.5 TP1, 1:2.5 TP2)
        let effectiveATR = max(atr14, symbol.pipSize * 5)
        let slDistance = effectiveATR * 1.65
        let isLong = (finalBias == .strongBuy || finalBias == .buy || (finalBias == .neutral && scoreSum >= 0))

        let entry = lastClose
        let stopLoss = isLong ? (entry - slDistance) : (entry + slDistance)
        let tp1 = isLong ? (entry + slDistance * 1.5) : (entry - slDistance * 1.5)
        let tp2 = isLong ? (entry + slDistance * 2.5) : (entry - slDistance * 2.5)

        return TechnicalAnalysisResult(
            symbol: symbol,
            timeframe: timeframe,
            currentPrice: lastClose,
            changePercent: changePct,
            bias: finalBias,
            confluenceScore: finalBias == .neutral ? min(normalized, 55) : normalized,
            rsi14: rsi14,
            ema9: ema9,
            ema21: ema21,
            ema50: ema50,
            ema200Last: ema200.last ?? nil,
            macdLine: macd.line,
            macdSignal: macd.signal,
            macdHistogram: macd.histogram,
            bbUpper: bb.upper,
            bbMiddle: bb.middle,
            bbLower: bb.lower,
            atr14: effectiveATR,
            supertrendBullish: supertrend.isBullish,
            supertrendValue: supertrend.value,
            marketStructure: structure,
            pivots: pivots,
            entryPrice: entry,
            stopLoss: stopLoss,
            takeProfit1: tp1,
            takeProfit2: tp2,
            indicatorBreakdown: breakdown,
            reasons: reasons
        )
    }

    // MARK: - Indicator Calculations

    func calculateEMA(values: [Double], period: Int) -> [Double?] {
        guard values.count >= period, period > 0 else {
            return Array(repeating: nil, count: values.count)
        }
        var result: [Double?] = Array(repeating: nil, count: values.count)
        let k = 2.0 / Double(period + 1)
        let initialSMA = values[0..<period].reduce(0, +) / Double(period)
        result[period - 1] = initialSMA
        var prev = initialSMA
        for i in period..<values.count {
            let ema = (values[i] - prev) * k + prev
            result[i] = ema
            prev = ema
        }
        return result
    }

    func calculateRSI(values: [Double], period: Int = 14) -> Double {
        guard values.count > period else { return 50.0 }
        var gains = 0.0
        var losses = 0.0
        for i in 1...period {
            let diff = values[i] - values[i - 1]
            if diff >= 0 { gains += diff } else { losses -= diff }
        }
        var avgGain = gains / Double(period)
        var avgLoss = losses / Double(period)

        for i in (period + 1)..<values.count {
            let diff = values[i] - values[i - 1]
            let g = diff > 0 ? diff : 0.0
            let l = diff < 0 ? -diff : 0.0
            avgGain = (avgGain * Double(period - 1) + g) / Double(period)
            avgLoss = (avgLoss * Double(period - 1) + l) / Double(period)
        }
        if avgLoss == 0 { return 100.0 }
        let rs = avgGain / avgLoss
        return 100.0 - (100.0 / (1.0 + rs))
    }

    func calculateMACD(values: [Double]) -> (line: Double, signal: Double, histogram: Double) {
        let ema12 = calculateEMA(values: values, period: 12)
        let ema26 = calculateEMA(values: values, period: 26)
        var macdSeries: [Double] = []
        for i in 0..<values.count {
            if let f = ema12[i], let s = ema26[i] {
                macdSeries.append(f - s)
            }
        }
        guard !macdSeries.isEmpty else { return (0, 0, 0) }
        let signalSeries = calculateEMA(values: macdSeries, period: 9)
        let lastMacd = macdSeries.last ?? 0
        let lastSignal = (signalSeries.last ?? nil) ?? lastMacd
        return (lastMacd, lastSignal, lastMacd - lastSignal)
    }

    func calculateBollingerBands(values: [Double], period: Int = 20, multiplier: Double = 2.0) -> (upper: [Double?], middle: [Double?], lower: [Double?]) {
        var upper: [Double?] = Array(repeating: nil, count: values.count)
        var middle: [Double?] = Array(repeating: nil, count: values.count)
        var lower: [Double?] = Array(repeating: nil, count: values.count)
        guard values.count >= period else { return (upper, middle, lower) }

        for i in (period - 1)..<values.count {
            let slice = values[(i - period + 1)...i]
            let mean = slice.reduce(0, +) / Double(period)
            let variance = slice.reduce(0) { $0 + pow($1 - mean, 2) } / Double(period)
            let std = sqrt(variance)
            middle[i] = mean
            upper[i] = mean + multiplier * std
            lower[i] = mean - multiplier * std
        }
        return (upper, middle, lower)
    }

    func calculateATR(candles: [Candle], period: Int = 14) -> Double {
        guard candles.count > period else { return 0.0 }
        var trs: [Double] = []
        for i in 1..<candles.count {
            let curr = candles[i]
            let prev = candles[i - 1]
            let tr = max(curr.high - curr.low, max(abs(curr.high - prev.close), abs(curr.low - prev.close)))
            trs.append(tr)
        }
        guard trs.count >= period else { return trs.reduce(0, +) / Double(max(1, trs.count)) }
        var atr = trs[0..<period].reduce(0, +) / Double(period)
        for i in period..<trs.count {
            atr = (atr * Double(period - 1) + trs[i]) / Double(period)
        }
        return atr
    }

    func calculateSupertrend(candles: [Candle], period: Int = 10, multiplier: Double = 3.0) -> (isBullish: Bool, value: Double) {
        let atr = calculateATR(candles: candles, period: period)
        guard let last = candles.last else { return (true, 0) }
        let hl2 = (last.high + last.low) / 2.0
        let upperBand = hl2 + multiplier * atr
        let lowerBand = hl2 - multiplier * atr

        // Determine bias over recent window
        let recent = candles.suffix(6)
        let avgClose = recent.map(\.close).reduce(0, +) / Double(max(1, recent.count))
        let isBullish = last.close >= avgClose
        return (isBullish, isBullish ? lowerBand : upperBand)
    }

    func calculatePivots(candles: [Candle]) -> PivotLevels {
        let window = candles.suffix(24)
        let high = window.map(\.high).max() ?? (candles.last?.high ?? 0)
        let low = window.map(\.low).min() ?? (candles.last?.low ?? 0)
        let close = candles.last?.close ?? 0
        let p = (high + low + close) / 3.0
        let r1 = (2 * p) - low
        let s1 = (2 * p) - high
        let r2 = p + (high - low)
        let s2 = p - (high - low)
        return PivotLevels(pivot: p, r1: r1, r2: r2, s1: s1, s2: s2)
    }

    func detectMarketStructure(candles: [Candle]) -> String {
        guard candles.count >= 24 else { return "Range" }
        let recent = Array(candles.suffix(24))
        let firstHalf = Array(recent.prefix(12))
        let secondHalf = Array(recent.suffix(12))

        let high1 = firstHalf.map(\.high).max() ?? 0
        let low1 = firstHalf.map(\.low).min() ?? 0
        let high2 = secondHalf.map(\.high).max() ?? 0
        let low2 = secondHalf.map(\.low).min() ?? 0

        if high2 > high1 && low2 > low1 {
            return "Bullish BOS (HH/HL)"
        } else if high2 < high1 && low2 < low1 {
            return "Bearish BOS (LH/LL)"
        } else if high2 > high1 {
            return "Bullish Sweep"
        } else if low2 < low1 {
            return "Bearish Sweep"
        }
        return "Consolidation"
    }

    func formatPrice(_ price: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", price)
    }
}
