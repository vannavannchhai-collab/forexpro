import SwiftUI

struct MarketSessionInfo: Identifiable {
    let id = UUID()
    let name: String
    let city: String
    let openHourUTC: Int
    let closeHourUTC: Int
    let volatilityNote: String
}

struct SessionsAndNewsView: View {
    @State private var now = Date()
    private let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private let sessions: [MarketSessionInfo] = [
        MarketSessionInfo(name: "Sydney", city: "AUD / NZD", openHourUTC: 22, closeHourUTC: 7, volatilityNote: "Low-Medium"),
        MarketSessionInfo(name: "Tokyo (Asian)", city: "JPY / XAU Range", openHourUTC: 0, closeHourUTC: 9, volatilityNote: "Medium"),
        MarketSessionInfo(name: "London", city: "EUR / GBP / XAU", openHourUTC: 8, closeHourUTC: 17, volatilityNote: "High (Killzone)"),
        MarketSessionInfo(name: "New York", city: "USD / XAU / BTC", openHourUTC: 13, closeHourUTC: 22, volatilityNote: "Very High (Overlap)")
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 14) {
                    // Local & UTC Clock Card
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Local Time")
                                .font(.caption)
                                .foregroundColor(.gray)
                            Text(formatClock(now, utc: false))
                                .font(.title2.bold().monospacedDigit())
                                .foregroundColor(.white)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("UTC Time")
                                .font(.caption)
                                .foregroundColor(.gray)
                            Text(formatClock(now, utc: true))
                                .font(.title2.bold().monospacedDigit())
                                .foregroundColor(.cyan)
                        }
                    }
                    .padding(16)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))

                    // Sessions List
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Global Forex Sessions")
                            .font(.headline)
                            .foregroundColor(.white)

                        ForEach(sessions) { session in
                            let open = isSessionOpen(session)
                            HStack {
                                Circle()
                                    .fill(open ? Color.green : Color.gray.opacity(0.4))
                                    .frame(width: 9, height: 9)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(session.name)
                                        .font(.subheadline.bold())
                                        .foregroundColor(.white)
                                    Text("\(session.city) • \(session.openHourUTC):00–\(session.closeHourUTC):00 UTC")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(open ? "OPEN" : "CLOSED")
                                        .font(.system(size: 10, weight: .bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background((open ? Color.green : Color.gray).opacity(0.2))
                                        .foregroundColor(open ? .green : .gray)
                                        .cornerRadius(6)
                                    Text(session.volatilityNote)
                                        .font(.caption2)
                                        .foregroundColor(.gray)
                                }
                            }
                            .padding(.vertical, 6)
                            if session.id != sessions.last?.id {
                                Divider().background(Color.white.opacity(0.07))
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))

                    // ICT Killzones & News Checklist
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ICT Killzones & USD News Rules")
                            .font(.headline)
                            .foregroundColor(.white)

                        killzoneRow("London Open Killzone", "07:00 – 10:00 UTC", "Best for EUR/GBP & XAU Sweep")
                        killzoneRow("NY Open Killzone", "12:00 – 15:00 UTC", "Highest Volume (London-NY Overlap)")
                        killzoneRow("High-Impact USD News", "CPI / NFP / FOMC / PPI", "Avoid 15m before & after release")
                    }
                    .padding(16)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
                }
                .padding(14)
            }
            .background(Color(red: 0.04, green: 0.05, blue: 0.08).ignoresSafeArea())
            .navigationTitle("Sessions & Killzones")
            .navigationBarTitleDisplayMode(.inline)
            .onReceive(timer) { now = $0 }
        }
        .navigationViewStyle(.stack)
    }

    private func killzoneRow(_ title: String, _ time: String, _ note: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bolt.fill")
                .foregroundColor(.orange)
                .font(.caption)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(.subheadline.bold()).foregroundColor(.white)
                    Spacer()
                    Text(time).font(.caption.monospacedDigit()).foregroundColor(.cyan)
                }
                Text(note).font(.caption).foregroundColor(.gray)
            }
        }
        .padding(.vertical, 4)
    }

    private func isSessionOpen(_ s: MarketSessionInfo) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let hour = cal.component(.hour, from: now)
        if s.openHourUTC < s.closeHourUTC {
            return hour >= s.openHourUTC && hour < s.closeHourUTC
        } else {
            return hour >= s.openHourUTC || hour < s.closeHourUTC
        }
    }

    private func formatClock(_ date: Date, utc: Bool) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        if utc { f.timeZone = TimeZone(secondsFromGMT: 0) }
        return f.string(from: date)
    }
}
