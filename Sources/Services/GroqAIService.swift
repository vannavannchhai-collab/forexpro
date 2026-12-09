import Foundation

final class GroqAIService {
    static let shared = GroqAIService()
    private init() {}

    func analyzeSetup(
        result: TechnicalAnalysisResult,
        htfBias: SignalBias?,
        apiKey: String
    ) async -> String {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            return buildLocalQuantSummary(result: result, htfBias: htfBias)
        }

        guard let url = URL(string: "https://api.groq.com/openai/v1/chat/completions") else {
            return buildLocalQuantSummary(result: result, htfBias: htfBias)
        }

        let dec = result.symbol.decimals
        let htfText = htfBias?.rawValue ?? "N/A"
        let prompt = """
        You are an institutional XAUUSD/Forex/Crypto Sniper Analyst. Analyze this live setup and reply concisely in Khmer (with English trading terms) in 4 bullet points:
        - Pair: \(result.symbol.rawValue) (\(result.timeframe.rawValue)) | Price: \(String(format: "%.\(dec)f", result.currentPrice))
        - HTF Trend Bias: \(htfText) | Confluence: \(result.confluenceScore)/100 (\(result.bias.rawValue))
        - Structure: \(result.marketStructure) | FVG: \(result.fvgZoneText)
        - RSI(14): \(String(format: "%.1f", result.rsi14)) | Stoch: \(String(format: "%.1f", result.stochK)) | VWAP: \(String(format: "%.\(dec)f", result.vwap))
        - Ichimoku: \(result.ichimokuBullish ? "Bullish Cloud" : "Bearish Cloud") | Supertrend: \(result.supertrendBullish ? "Bullish" : "Bearish")
        - Entry: \(String(format: "%.\(dec)f", result.entryPrice)) | SL: \(String(format: "%.\(dec)f", result.stopLoss)) | TP1: \(String(format: "%.\(dec)f", result.takeProfit1)) | TP2: \(String(format: "%.\(dec)f", result.takeProfit2))

        Give: 1) Verdict (Execute / Wait), 2) HTF Alignment check, 3) Best confirmation to wait for, 4) Invalidation level. Keep under 110 words.
        """

        let body: [String: Any] = [
            "model": "llama-3.3-70b-versatile",
            "temperature": 0.2,
            "max_tokens": 350,
            "messages": [
                ["role": "system", "content": "You are a precise, risk-first Forex & Gold trading analyst."],
                ["role": "user", "content": prompt]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let first = choices.first,
               let msg = first["message"] as? [String: Any],
               let content = msg["content"] as? String {
                return content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } catch {
            // Fall back to local quantitative summary
        }

        return buildLocalQuantSummary(result: result, htfBias: htfBias)
    }

    private func buildLocalQuantSummary(result: TechnicalAnalysisResult, htfBias: SignalBias?) -> String {
        let dec = result.symbol.decimals
        let aligned: String
        if let htf = htfBias {
            let sameDir = (htf == .buy || htf == .strongBuy) && (result.bias == .buy || result.bias == .strongBuy)
                || (htf == .sell || htf == .strongSell) && (result.bias == .sell || result.bias == .strongSell)
            aligned = sameDir ? "ស្របតាមនិន្នាការធំ (\(htf.rawValue))" : "ប្រឆាំងនិន្នាការធំ (\(htf.rawValue)) — គួរប្រុងប្រយ័ត្ន"
        } else {
            aligned = "កំពុងត្រួតពិនិត្យ HTF"
        }

        return """
        • ទិសដៅ៖ \(result.bias.khmerLabel) (\(result.confluenceScore)%) — \(aligned)
        • រចនាសម្ព័ន្ធ & FVG៖ \(result.marketStructure) | \(result.fvgZoneText)
        • ផែនការជួញដូរ៖ Entry \(String(format: "%.\(dec)f", result.entryPrice)) | SL \(String(format: "%.\(dec)f", result.stopLoss)) | TP1 \(String(format: "%.\(dec)f", result.takeProfit1))
        • ចំណាំ៖ បន្ថែម Groq API Key (ឥតគិតថ្លៃ) ក្នុង Settings ដើម្បីបើក AI Llama-3.3-70B វិភាគជម្រៅ។
        """
    }
}
