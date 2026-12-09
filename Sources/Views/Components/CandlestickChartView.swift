import SwiftUI

struct CandlestickChartView: View {
    let candles: [Candle]
    let analysis: TechnicalAnalysisResult?
    let symbol: ForexSymbol
    let showEMA: Bool
    let showBollinger: Bool
    let showLevels: Bool

    @State private var selectedIndex: Int? = nil
    @State private var visibleCount: Int = 65

    private var displayedCandles: [Candle] {
        Array(candles.suffix(visibleCount))
    }

    private var offsetIndex: Int {
        max(0, candles.count - displayedCandles.count)
    }

    var body: some View {
        VStack(spacing: 6) {
            // Crosshair OHLC HUD
            if let idx = selectedIndex, idx >= 0, idx < displayedCandles.count {
                let c = displayedCandles[idx]
                HStack(spacing: 10) {
                    Text(shortTime(c.date))
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.gray)
                    ohlcTag("O", c.open)
                    ohlcTag("H", c.high)
                    ohlcTag("L", c.low)
                    ohlcTag("C", c.close, color: c.isBullish ? Color(red: 0, green: 0.9, blue: 0.46) : Color(red: 1, green: 0.32, blue: 0.32))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.06))
                .cornerRadius(6)
            } else {
                HStack(spacing: 12) {
                    if showEMA {
                        legendDot("EMA 9", Color.cyan)
                        legendDot("EMA 21", Color.orange)
                        legendDot("EMA 50", Color.purple)
                    }
                    if showBollinger {
                        legendDot("BB (20,2)", Color.blue.opacity(0.75))
                    }
                    Spacer()
                    Text("Touch & drag to inspect")
                        .font(.caption2)
                        .foregroundColor(.gray.opacity(0.8))
                }
                .padding(.horizontal, 6)
            }

            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                let chartRightMargin: CGFloat = 58
                let plotWidth = max(40, width - chartRightMargin)
                let slice = displayedCandles

                let priceBounds = computePriceBounds(slice: slice)
                let minP = priceBounds.min
                let maxP = priceBounds.max
                let range = max(maxP - minP, symbol.pipSize * 2)

                ZStack(alignment: .topLeading) {
                    Canvas { context, size in
                        guard !slice.isEmpty else { return }
                        let stepX = plotWidth / CGFloat(slice.count)
                        let candleW = max(2.0, min(9.0, stepX * 0.66))

                        func yPos(_ price: Double) -> CGFloat {
                            let norm = (price - minP) / range
                            return height - CGFloat(norm) * (height - 16) - 8
                        }

                        // Grid lines + Price Axis Labels
                        for i in 0...4 {
                            let frac = Double(i) / 4.0
                            let p = minP + range * frac
                            let y = yPos(p)
                            var gridPath = Path()
                            gridPath.move(to: CGPoint(x: 0, y: y))
                            gridPath.addLine(to: CGPoint(x: plotWidth, y: y))
                            context.stroke(gridPath, with: .color(.white.opacity(0.06)), lineWidth: 1)

                            let label = String(format: "%.\(symbol.decimals)f", p)
                            context.draw(
                                Text(label).font(.system(size: 9, design: .monospaced)).foregroundColor(.gray),
                                at: CGPoint(x: plotWidth + 29, y: y),
                                anchor: .center
                            )
                        }

                        // Bollinger Bands
                        if showBollinger, let res = analysis {
                            drawLineSeries(context: context, series: res.bbUpper, offset: offsetIndex, count: slice.count, stepX: stepX, yPos: yPos, color: .blue.opacity(0.45), width: 1.0)
                            drawLineSeries(context: context, series: res.bbLower, offset: offsetIndex, count: slice.count, stepX: stepX, yPos: yPos, color: .blue.opacity(0.45), width: 1.0)
                        }

                        // EMA Overlays
                        if showEMA, let res = analysis {
                            drawLineSeries(context: context, series: res.ema50, offset: offsetIndex, count: slice.count, stepX: stepX, yPos: yPos, color: .purple.opacity(0.85), width: 1.3)
                            drawLineSeries(context: context, series: res.ema21, offset: offsetIndex, count: slice.count, stepX: stepX, yPos: yPos, color: .orange.opacity(0.9), width: 1.3)
                            drawLineSeries(context: context, series: res.ema9, offset: offsetIndex, count: slice.count, stepX: stepX, yPos: yPos, color: .cyan.opacity(0.95), width: 1.4)
                        }

                        // Candlesticks
                        let bullColor = Color(red: 0.0, green: 0.90, blue: 0.46)
                        let bearColor = Color(red: 1.0, green: 0.30, blue: 0.35)

                        for (i, c) in slice.enumerated() {
                            let centerX = (CGFloat(i) + 0.5) * stepX
                            let yHigh = yPos(c.high)
                            let yLow = yPos(c.low)
                            let yOpen = yPos(c.open)
                            let yClose = yPos(c.close)
                            let color = c.isBullish ? bullColor : bearColor

                            var wick = Path()
                            wick.move(to: CGPoint(x: centerX, y: yHigh))
                            wick.addLine(to: CGPoint(x: centerX, y: yLow))
                            context.stroke(wick, with: .color(color), lineWidth: 1.1)

                            let top = min(yOpen, yClose)
                            let bodyH = max(1.5, abs(yClose - yOpen))
                            let rect = CGRect(x: centerX - candleW / 2.0, y: top, width: candleW, height: bodyH)
                            context.fill(Path(rect), with: .color(color))
                        }

                        // Entry / SL / TP Levels
                        if showLevels, let res = analysis {
                            drawHorizontalLevel(context: context, price: res.takeProfit1, label: "TP1", yPos: yPos, plotWidth: plotWidth, color: Color(red: 0, green: 0.9, blue: 0.46))
                            drawHorizontalLevel(context: context, price: res.entryPrice, label: "ENT", yPos: yPos, plotWidth: plotWidth, color: .cyan)
                            drawHorizontalLevel(context: context, price: res.stopLoss, label: "SL", yPos: yPos, plotWidth: plotWidth, color: Color(red: 1, green: 0.3, blue: 0.35))
                        }

                        // Crosshair Line
                        if let idx = selectedIndex, idx >= 0, idx < slice.count {
                            let cx = (CGFloat(idx) + 0.5) * stepX
                            let cy = yPos(slice[idx].close)
                            var vLine = Path()
                            vLine.move(to: CGPoint(x: cx, y: 0))
                            vLine.addLine(to: CGPoint(x: cx, y: height))
                            context.stroke(vLine, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))

                            var hLine = Path()
                            hLine.move(to: CGPoint(x: 0, y: cy))
                            hLine.addLine(to: CGPoint(x: plotWidth, y: cy))
                            context.stroke(hLine, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard !slice.isEmpty else { return }
                                let stepX = plotWidth / CGFloat(slice.count)
                                let idx = Int(value.location.x / stepX)
                                selectedIndex = max(0, min(slice.count - 1, idx))
                            }
                            .onEnded { _ in
                                selectedIndex = nil
                            }
                    )
                }
            }
            .frame(height: 250)
            .background(Color(red: 0.06, green: 0.08, blue: 0.11))
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private func computePriceBounds(slice: [Candle]) -> (min: Double, max: Double) {
        var lo = slice.map(\.low).min() ?? 0
        var hi = slice.map(\.high).max() ?? 1
        if showLevels, let res = analysis {
            lo = min(lo, min(res.stopLoss, res.takeProfit1))
            hi = max(hi, max(res.stopLoss, res.takeProfit1))
        }
        let pad = (hi - lo) * 0.08
        return (lo - pad, hi + pad)
    }

    private func drawLineSeries(
        context: GraphicsContext,
        series: [Double?],
        offset: Int,
        count: Int,
        stepX: CGFloat,
        yPos: (Double) -> CGFloat,
        color: Color,
        width: CGFloat
    ) {
        var path = Path()
        var started = false
        for i in 0..<count {
            let globalIdx = offset + i
            guard globalIdx < series.count, let val = series[globalIdx] else {
                started = false
                continue
            }
            let pt = CGPoint(x: (CGFloat(i) + 0.5) * stepX, y: yPos(val))
            if !started {
                path.move(to: pt)
                started = true
            } else {
                path.addLine(to: pt)
            }
        }
        context.stroke(path, with: .color(color), lineWidth: width)
    }

    private func drawHorizontalLevel(
        context: GraphicsContext,
        price: Double,
        label: String,
        yPos: (Double) -> CGFloat,
        plotWidth: CGFloat,
        color: Color
    ) {
        let y = yPos(price)
        guard y >= 4 && y <= 246 else { return }
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y))
        line.addLine(to: CGPoint(x: plotWidth, y: y))
        context.stroke(line, with: .color(color.opacity(0.8)), style: StrokeStyle(lineWidth: 1.0, dash: [5, 4]))

        let pillRect = CGRect(x: plotWidth + 2, y: y - 8, width: 52, height: 16)
        context.fill(Path(roundedRect: pillRect, cornerRadius: 4), with: .color(color.opacity(0.22)))
        context.draw(
            Text(label).font(.system(size: 8, weight: .bold)).foregroundColor(color),
            at: CGPoint(x: plotWidth + 28, y: y),
            anchor: .center
        )
    }

    private func legendDot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).font(.system(size: 10, weight: .medium)).foregroundColor(.gray)
        }
    }

    private func ohlcTag(_ label: String, _ val: Double, color: Color = .white) -> some View {
        HStack(spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.gray)
            Text(String(format: "%.\(symbol.decimals)f", val))
                .font(.caption2.monospacedDigit().bold())
                .foregroundColor(color)
        }
    }

    private func shortTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd HH:mm"
        return f.string(from: date)
    }
}
