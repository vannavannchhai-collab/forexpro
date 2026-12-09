import os
from typing import Optional
from fastapi import FastAPI, Header, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
import MetaTrader5 as mt5

app = FastAPI(title="ForexPro AI - MT5 Bridge", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

API_KEY = os.getenv("MT5_BRIDGE_KEY", "")

TIMEFRAME_MAP = {
    "M5": mt5.TIMEFRAME_M5,
    "M15": mt5.TIMEFRAME_M15,
    "M30": mt5.TIMEFRAME_M30,
    "H1": mt5.TIMEFRAME_H1,
    "H4": mt5.TIMEFRAME_H4,
    "D1": mt5.TIMEFRAME_D1,
}


def verify_key(x_api_key: Optional[str]):
    if API_KEY and x_api_key != API_KEY:
        raise HTTPException(status_code=401, detail="Invalid API Key")


def ensure_mt5():
    if not mt5.initialize():
        raise HTTPException(status_code=503, detail=f"MT5 init failed: {mt5.last_error()}")


@app.get("/health")
def health(x_api_key: Optional[str] = Header(default=None)):
    verify_key(x_api_key)
    ensure_mt5()
    acc = mt5.account_info()
    return {
        "status": "ok",
        "broker": acc.company if acc else "Unknown",
        "server": acc.server if acc else "Unknown",
        "login": acc.login if acc else 0,
    }


@app.get("/candles")
def get_candles(
    symbol: str = Query(..., description="MT5 symbol e.g. XAUUSD or XAUUSDm"),
    timeframe: str = Query("M15", description="M5, M15, M30, H1, H4, D1"),
    count: int = Query(180, ge=20, le=500),
    x_api_key: Optional[str] = Header(default=None),
):
    verify_key(x_api_key)
    ensure_mt5()

    tf = TIMEFRAME_MAP.get(timeframe.upper())
    if tf is None:
        raise HTTPException(status_code=400, detail="Unsupported timeframe")

    # Ensure symbol is visible in Market Watch
    if not mt5.symbol_select(symbol, True):
        raise HTTPException(status_code=404, detail=f"Symbol '{symbol}' not found in MT5")

    rates = mt5.copy_rates_from_pos(symbol, tf, 0, count)
    if rates is None or len(rates) == 0:
        raise HTTPException(status_code=500, detail=f"No rates returned: {mt5.last_error()}")

    tick = mt5.symbol_info_tick(symbol)
    candles = []
    for r in rates:
        candles.append({
            "time": int(r["time"]),
            "open": float(r["open"]),
            "high": float(r["high"]),
            "low": float(r["low"]),
            "close": float(r["close"]),
            "volume": float(r["tick_volume"]),
        })

    return {
        "symbol": symbol,
        "timeframe": timeframe.upper(),
        "bid": float(tick.bid) if tick else candles[-1]["close"],
        "ask": float(tick.ask) if tick else candles[-1]["close"],
        "candles": candles,
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=int(os.getenv("PORT", "8000")))
