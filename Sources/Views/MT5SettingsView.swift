import SwiftUI

struct MT5SettingsView: View {
    @EnvironmentObject var store: MarketStore
    @Environment(\.dismiss) private var dismiss

    @State private var serverURL: String = ""
    @State private var apiKey: String = ""
    @State private var symbolSuffix: String = ""
    @State private var twelveDataKey: String = ""
    @State private var groqKey: String = ""
    @State private var selectedMode: DataSourceMode = .auto
    @State private var testStatus: String? = nil
    @State private var testSuccess: Bool = false
    @State private var isTesting: Bool = false

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Data Source Mode")) {
                    Picker("Source", selection: $selectedMode) {
                        ForEach(DataSourceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section(
                    header: Text("TwelveData Real Spot API (XAU/USD & Forex)"),
                    footer: Text("ដាក់ TwelveData API Key (ឥតគិតថ្លៃពី twelvedata.com) ដើម្បីទាញតម្លៃ Spot XAU/USD និង Forex ពិតផ្ទាល់លើ iPhone ដោយមិនបាច់បើក MT5 Bridge។ ចំណែក BTC/USD ទាញផ្ទាល់ពី Binance ដោយស្វ័យប្រវត្តិ។")
                ) {
                    SecureField("TwelveData API Key", text: $twelveDataKey)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }

                Section(
                    header: Text("Groq AI Analyst (Llama-3.3-70B)"),
                    footer: Text("ដាក់ Groq API Key (ឥតគិតថ្លៃពី console.groq.com) ដើម្បីឱ្យ AI វិភាគជម្រៅលើ Setup ផ្ទាល់។")
                ) {
                    SecureField("Groq API Key (gsk_...)", text: $groqKey)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }

                Section(
                    header: Text("MT5 Bridge Connection (Optional)"),
                    footer: Text("ដាក់ URL របស់ mt5_server.py ដែលកំពុងរត់ជាមួយ MT5 លើ Windows/VPS។ សម្រាប់ Exness Standard/Pro សូមដាក់ Suffix 'm' (ឧ. XAUUSDm)។")
                ) {
                    TextField("Server URL (e.g. https://mt5.yourdomain.com)", text: $serverURL)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    TextField("Exness / Broker Suffix (e.g. m)", text: $symbolSuffix)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    SecureField("Bridge API Key (Optional)", text: $apiKey)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }

                Section {
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView().padding(.trailing, 6)
                            } else {
                                Image(systemName: "network")
                            }
                            Text(isTesting ? "Testing MT5..." : "Test MT5 Connection")
                        }
                        .foregroundColor(.cyan)
                    }
                    .disabled(isTesting || serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let status = testStatus {
                        Text(status)
                            .font(.caption)
                            .foregroundColor(testSuccess ? .green : .red)
                    }
                }
            }
            .navigationTitle("Market & AI Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveMT5Settings(
                            url: serverURL,
                            apiKey: apiKey,
                            suffix: symbolSuffix,
                            twelveDataKey: twelveDataKey,
                            mode: selectedMode,
                            groqKey: groqKey
                        )
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                serverURL = store.mt5ServerURL
                apiKey = store.mt5ApiKey
                symbolSuffix = store.mt5SymbolSuffix
                twelveDataKey = store.twelveDataKey
                groqKey = store.groqApiKey
                selectedMode = store.sourceMode
            }
        }
        .navigationViewStyle(.stack)
    }

    private func testConnection() async {
        isTesting = true
        testStatus = nil
        let result = await MarketDataService.shared.testMT5Connection(
            serverURL: serverURL,
            apiKey: apiKey
        )
        testSuccess = result.ok
        testStatus = result.message
        isTesting = false
    }
}
