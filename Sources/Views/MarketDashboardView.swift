import SwiftUI

struct MarketDashboardView: View {
    @EnvironmentObject var store: MarketStore
    @State private var copiedText: String? = nil
    @State private var showMT5Settings: Bool = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    watchlistStrip
                    activePairHeader
                    timeframeBar

                    CandlestickChartView(
                        candles: store.candles,
                        analysis: store.analysis,
                        symbol: store.selectedSymbol,
                        showEMA: store.showEMA,
                        showBollinger: store.showBollinger,
                        showLevels: store.showLevels
                    )

                    overlayToggleBar

                    if let analysis = store.analysis {
                        sniperSignalCard(analysis)
                        aiAnalystCard
                        indicatorMatrixCard(analysis)
                        pivotLevelsCard(analysis)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
            .background(Color(red: 0.04, green: 0.05, blue: 0.08).ignoresSafeArea())
            .navigationTitle("ForexPro AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showMT5Settings = true
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.feedOrigin.color)
                                .frame(width: 8, height: 8)
                            Text(store.feedOrigin.rawValue)
                                .font(.caption2.bold())
                                .foregroundColor(store.feedOrigin.color)
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            showMT5Settings = true
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .foregroundColor(.gray)
                        }

                        Button {
                            Task { await store.refreshActiveSymbol() }
                        } label: {
                            if store.isLoading {
                                ProgressView().scaleEffect(0.8)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundColor(.cyan)
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showMT5Settings) {
                MT5SettingsView()
                    .environmentObject(store)
            }
        }
        .navigationViewStyle(.stack)
    }

    private var watchlistStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ForexSymbol.allCases) { sym in
                    let isSelected = store.selectedSymbol == sym
                    Button {
                        store.select(symbol: sym)
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(sym.badgeColor)
                                .frame(width: 7, height: 7)
                            Text(sym.rawValue)
                                .font(.caption.bold())
                                .foregroundColor(isSelected ? .black : .white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isSelected ? Color.cyan : Color.white.opacity(0.08))
                        .cornerRadius(20)
                    }
                }
            }
        }
    }

    private var activePairHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(store.selectedSymbol.rawValue)
                        .font(.title2.bold())
                        .foregroundColor(.white)
                    if let htf = store.htfBias {
                        Text("\(store.selectedTimeframe.higherTimeframe.rawValue): \(htf.rawValue)")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(htf.color.opacity(0.18))
                            .foregroundColor(htf.color)
                            .cornerRadius(5)
                    }
                }

                if let analysis = store.analysis {
                    HStack(spacing: 8) {
                        Text(String(format: "%.\(store.selectedSymbol.decimals)f", analysis.currentPrice))
                            .font(.system(size: 26, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)

                        let isPos = analysis.changePercent >= 0
                        Text(String(format: "%+.2f%%", analysis.changePercent))
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((isPos ? Color.green : Color.red).opacity(0.2))
                            .foregroundColor(isPos ? .green : .red)
                            .cornerRadius(6)
                    }
                }
            }
            Spacer()
            if let analysis = store.analysis {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(analysis.bias.rawValue)
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(analysis.bias.color.opacity(0.22))
                        .foregroundColor(analysis.bias.color)
                        .cornerRadius(8)
                    Text("Score: \(analysis.confluenceScore)%")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(14)
        .background(Color(red: 0.08, green: 0.10, blue: 0.14))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var timeframeBar: some View {
        HStack(spacing: 6) {
            ForEach(Timeframe.allCases) { tf in
                let active = store.selectedTimeframe == tf
                Button {
                    store.select(timeframe: tf)
                } label: {
                    Text(tf.rawValue)
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(active ? Color.cyan.opacity(0.25) : Color.white.opacity(0.05))
                        .foregroundColor(active ? .cyan : .gray)
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(active ? Color.cyan : Color.clear, lineWidth: 1)
                        )
                }
            }
        }
    }

    private var overlayToggleBar: some View {
        HStack(spacing: 10) {
            toggleChip("EMA 9/21/50", isOn: $store.showEMA, color: .cyan)
            toggleChip("Bollinger", isOn: $store.showBollinger, color: .blue)
            toggleChip("Entry/SL/TP", isOn: $store.showLevels, color: .green)
            Spacer()
        }
    }

    private func toggleChip(_ title: String, isOn: Binding<Bool>, color: Color) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.caption2.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isOn.wrappedValue ? color.opacity(0.22) : Color.white.opacity(0.05))
                .foregroundColor(isOn.wrappedValue ? color : .gray)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isOn.wrappedValue ? color.opacity(0.7) : Color.clear, lineWidth: 1)
                )
        }
    }

    private func sniperSignalCard(_ res: TechnicalAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Sniper Signal Setup", systemImage: "scope")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text(res.bias.khmerLabel)
                    .font(.caption.bold())
                    .foregroundColor(res.bias.color)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Confluence Strength")
                        .font(.caption)
                        .foregroundColor(.gray)
                    Spacer()
                    Text("\(res.confluenceScore)/100")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundColor(res.bias.color)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(res.bias.color)
                            .frame(width: g.size.width * CGFloat(res.confluenceScore) / 100.0)
                    }
                }
                .frame(height: 7)
            }

            HStack(spacing: 8) {
                levelBox("ENTRY", res.entryPrice, color: .cyan, decimals: res.symbol.decimals)
                levelBox("STOP LOSS", res.stopLoss, color: .red, decimals: res.symbol.decimals)
                levelBox("TP1 (1.5R)", res.takeProfit1, color: .green, decimals: res.symbol.decimals)
                levelBox("TP2 (2.5R)", res.takeProfit2, color: Color(red: 0, green: 0.9, blue: 0.46), decimals: res.symbol.decimals)
            }

            if !res.reasons.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(res.reasons.prefix(4), id: \.self) { reason in
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption2)
                                .foregroundColor(res.bias.color)
                            Text(reason)
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.85))
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(Color(red: 0.08, green: 0.10, blue: 0.14))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var aiAnalystCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("AI Deep Analysis", systemImage: "sparkles")
                    .font(.headline)
                    .foregroundColor(.cyan)
                Spacer()
                Button {
                    Task { await store.runAIReview() }
                } label: {
                    if store.isLoadingAI {
                        ProgressView().scaleEffect(0.75)
                    } else {
                        Text("Analyze Now")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.cyan.opacity(0.2))
                            .foregroundColor(.cyan)
                            .cornerRadius(6)
                    }
                }
            }

            if store.aiReviewText.isEmpty {
                Text("កំពុងវិភាគទិន្នន័យ MTF & SMC...")
                    .font(.caption)
                    .foregroundColor(.gray)
            } else {
                Text(store.aiReviewText)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.92))
                    .lineSpacing(4)
            }
        }
        .padding(14)
        .background(Color(red: 0.08, green: 0.10, blue: 0.14))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.28), lineWidth: 1))
    }

    private func levelBox(_ title: String, _ value: Double, color: Color, decimals: Int) -> some View {
        let formatted = String(format: "%.\(decimals)f", value)
        return Button {
            UIPasteboard.general.string = formatted
            copiedText = "\(title): \(formatted)"
        } label: {
            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.gray)
                Text(formatted)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .background(color.opacity(0.10))
            .cornerRadius(8)
        }
    }

    private func indicatorMatrixCard(_ res: TechnicalAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("7-Formula Matrix")
                .font(.headline)
                .foregroundColor(.white)

            ForEach(res.indicatorBreakdown) { item in
                HStack {
                    Text(item.name)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.9))
                    Spacer()
                    Text(item.valueText)
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.gray)
                        .padding(.trailing, 8)
                    Text(item.bias.rawValue)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(item.bias.color.opacity(0.18))
                        .foregroundColor(item.bias.color)
                        .cornerRadius(6)
                }
                .padding(.vertical, 4)
                if item.id != res.indicatorBreakdown.last?.id {
                    Divider().background(Color.white.opacity(0.07))
                }
            }
        }
        .padding(14)
        .background(Color(red: 0.08, green: 0.10, blue: 0.14))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func pivotLevelsCard(_ res: TechnicalAnalysisResult) -> some View {
        let dec = res.symbol.decimals
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Classic Pivot & ATR")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text("ATR(14): \(String(format: "%.\(dec)f", res.atr14))")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.cyan)
            }

            HStack(spacing: 8) {
                pivotPill("S2", res.pivots.s2, .red, dec)
                pivotPill("S1", res.pivots.s1, .orange, dec)
                pivotPill("P", res.pivots.pivot, .white, dec)
                pivotPill("R1", res.pivots.r1, .mint, dec)
                pivotPill("R2", res.pivots.r2, .green, dec)
            }
        }
        .padding(14)
        .background(Color(red: 0.08, green: 0.10, blue: 0.14))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func pivotPill(_ label: String, _ val: Double, _ color: Color, _ dec: Int) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.caption2.bold()).foregroundColor(color)
            Text(String(format: "%.\(dec)f", val))
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.white.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05))
        .cornerRadius(8)
    }
}
