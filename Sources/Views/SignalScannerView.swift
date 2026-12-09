import SwiftUI

struct SignalScannerView: View {
    @EnvironmentObject var store: MarketStore

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 12) {
                    // Timeframe filter bar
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
                            }
                        }
                    }

                    if store.scannerQuotes.isEmpty {
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("កំពុងស្កេនទីផ្សារទាំងអស់...")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 60)
                    } else {
                        ForEach(store.scannerQuotes) { quote in
                            scannerRow(quote)
                        }
                    }
                }
                .padding(14)
            }
            .background(Color(red: 0.04, green: 0.05, blue: 0.08).ignoresSafeArea())
            .navigationTitle("Market Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await store.scanAllPairs() }
                    } label: {
                        if store.isScanningAll {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .foregroundColor(.cyan)
                        }
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func scannerRow(_ quote: TickerQuote) -> some View {
        Button {
            store.select(symbol: quote.symbol)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(quote.symbol.badgeColor)
                    .frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(quote.symbol.rawValue)
                            .font(.headline)
                            .foregroundColor(.white)
                        Text(quote.isLive ? "LIVE" : "SIM")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background((quote.isLive ? Color.green : Color.orange).opacity(0.2))
                            .foregroundColor(quote.isLive ? .green : .orange)
                            .cornerRadius(4)
                    }
                    Text("RSI(14): \(String(format: "%.1f", quote.rsi14))")
                        .font(.caption)
                        .foregroundColor(.gray)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(String(format: "%.\(quote.symbol.decimals)f", quote.price))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundColor(.white)
                    Text(String(format: "%+.2f%%", quote.changePercent))
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(quote.changePercent >= 0 ? .green : .red)
                }

                VStack(alignment: .trailing, spacing: 4) {
                    Text(quote.bias.rawValue)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(quote.bias.color.opacity(0.2))
                        .foregroundColor(quote.bias.color)
                        .cornerRadius(6)
                    Text("\(quote.confluenceScore)%")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundColor(.gray)
                }
            }
            .padding(14)
            .background(Color(red: 0.08, green: 0.10, blue: 0.14))
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(store.selectedSymbol == quote.symbol ? Color.cyan.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }
}
