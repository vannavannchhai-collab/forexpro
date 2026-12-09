import SwiftUI

struct RiskCalculatorView: View {
    @State private var selectedSymbol: ForexSymbol = .xauusd
    @State private var balanceText: String = "1000"
    @State private var riskPercent: Double = 1.0
    @State private var stopLossPipsText: String = "35"
    @State private var rewardRatio: Double = 2.0

    private var balance: Double { Double(balanceText) ?? 0 }
    private var slPips: Double { max(1, Double(stopLossPipsText) ?? 1) }

    private var riskAmountUSD: Double {
        balance * (riskPercent / 100.0)
    }

    private var recommendedLotSize: Double {
        let denom = slPips * selectedSymbol.pipValuePerStandardLot
        guard denom > 0 else { return 0 }
        return max(0.01, (riskAmountUSD / denom))
    }

    private var potentialProfitUSD: Double {
        riskAmountUSD * rewardRatio
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Output Result Card
                    VStack(spacing: 12) {
                        Text("Recommended Position Size")
                            .font(.caption.bold())
                            .foregroundColor(.gray)
                        Text(String(format: "%.2f Lots", recommendedLotSize))
                            .font(.system(size: 38, weight: .bold, design: .monospaced))
                            .foregroundColor(.cyan)

                        HStack(spacing: 12) {
                            metricBox("Risk Amount", String(format: "$%.2f", riskAmountUSD), .red)
                            metricBox("Target Profit", String(format: "$%.2f", potentialProfitUSD), .green)
                            metricBox("R:R Ratio", String(format: "1 : %.1f", rewardRatio), .orange)
                        }
                    }
                    .padding(18)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.cyan.opacity(0.35), lineWidth: 1))

                    // Inputs Card
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Parameters (គណនាហានិភ័យ)")
                            .font(.headline)
                            .foregroundColor(.white)

                        // Pair Picker
                        HStack {
                            Text("Pair")
                                .foregroundColor(.gray)
                            Spacer()
                            Picker("Pair", selection: $selectedSymbol) {
                                ForEach(ForexSymbol.allCases) { sym in
                                    Text(sym.rawValue).tag(sym)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.cyan)
                        }

                        Divider().background(Color.white.opacity(0.08))

                        // Account Balance
                        HStack {
                            Text("Account Balance ($)")
                                .foregroundColor(.gray)
                            Spacer()
                            TextField("1000", text: $balanceText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.white)
                                .frame(width: 120)
                                .padding(8)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(8)
                        }

                        // Stop Loss Pips
                        HStack {
                            Text("Stop Loss (Pips)")
                                .foregroundColor(.gray)
                            Spacer()
                            TextField("35", text: $stopLossPipsText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.white)
                                .frame(width: 120)
                                .padding(8)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(8)
                        }

                        // Risk % Presets + Slider
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Risk Per Trade")
                                    .foregroundColor(.gray)
                                Spacer()
                                Text(String(format: "%.1f%%", riskPercent))
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(.orange)
                            }
                            HStack(spacing: 8) {
                                ForEach([0.5, 1.0, 2.0, 3.0, 5.0], id: \.self) { preset in
                                    Button {
                                        riskPercent = preset
                                    } label: {
                                        Text("\(String(format: "%.1f", preset))%")
                                            .font(.caption.bold())
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .background(riskPercent == preset ? Color.orange.opacity(0.28) : Color.white.opacity(0.06))
                                            .foregroundColor(riskPercent == preset ? .orange : .gray)
                                            .cornerRadius(8)
                                    }
                                }
                            }
                        }

                        // Reward Ratio
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Take Profit R:R")
                                    .foregroundColor(.gray)
                                Spacer()
                                Text(String(format: "1 : %.1f", rewardRatio))
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(.green)
                            }
                            Slider(value: $rewardRatio, in: 1.0...5.0, step: 0.5)
                                .tint(.green)
                        }
                    }
                    .padding(16)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
                }
                .padding(14)
            }
            .background(Color(red: 0.04, green: 0.05, blue: 0.08).ignoresSafeArea())
            .navigationTitle("Lot Calculator")
            .navigationBarTitleDisplayMode(.inline)
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func metricBox(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.gray)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.12))
        .cornerRadius(10)
    }
}
