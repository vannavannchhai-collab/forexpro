# ForexPro AI — iOS Forex & Gold Market Analyzer

កម្មវិធីវិភាគទីផ្សារ **Forex, Gold (XAU/USD) & Crypto (BTC/USD)** ពេញលេញសម្រាប់ iPhone (iOS 16.0+) ដែល Build ជា Unsigned `.ipa` តាមរយៈ GitHub Actions ដោយស្វ័យប្រវត្តិ (អាចដំឡើងតាម ESign, TrollStore ឬ AltStore)។

## មុខងារសំខាន់ៗ (Features)
- **Live Market Data**: ទាញទិន្នន័យតម្លៃផ្ទាល់ពី Yahoo Finance API (មិនបាច់ប្រើ API Key) សម្រាប់ `XAU/USD`, `BTC/USD`, `EUR/USD`, `GBP/USD`, `USD/JPY`, `AUD/USD`, `GBP/JPY` ជាមួយ Simulated Fallback ពេលគ្មានអ៊ីនធឺណិត។
- **Interactive Candlestick Chart**: ក្រាហ្វិកទៀន SwiftUI Canvas លឿនរលូន មាន EMA (9, 21, 50), Bollinger Bands, Entry/SL/TP Lines និង Crosshair Touch Inspection។
- **7-Indicator Sniper Engine**: គណនា EMA 9/21/50/200, RSI (14), MACD (12/26/9), Bollinger Bands, Supertrend, ATR (14), និង Classic Pivot Points រួមទាំង SMC Swing Structure ដើម្បីចេញ Confluence Score (0–100%) និង Entry/SL/TP។
- **Multi-Pair Scanner**: ស្កេនគូរូបិយប័ណ្ណទាំងអស់ព្រមគ្នា និងរៀបលំដាប់តាម Setup ល្អបំផុត។
- **Lot Size & Risk Calculator**: គណនា Lot Size, Risk ($), និង Potential Profit ដោយស្វ័យប្រវត្តិ។
- **Sessions & Killzones**: ម៉ោងទីផ្សារ Sydney, Tokyo, London, New York និង ICT Killzones។

## របៀប Build `.ipa` នៅលើ GitHub Actions
1. Upload ឯកសារទាំងអស់ក្នុង Folder នេះទៅ GitHub Repository របស់អ្នក (branch `main`)។
2. ចូលទៅ Tab **Actions** នៅលើ GitHub ហើយរង់ចាំ Workflow **Build Unsigned iOS IPA** ដំណើរការចប់ (~2-3 នាទី)។
3. ទាញយក **ForexAnalyzerPro-Unsigned-IPA** ពី Artifacts ហើយ Sign ដំឡើងតាម **ESign** នៅលើ iPhone។
