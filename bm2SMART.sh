#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

if [ ! -d ".venv" ]; then
    echo "Creating Python virtual environment..."
    python -m venv .venv
    .venv/bin/pip install --upgrade pip
    .venv/bin/pip install bleak pycryptodome
fi

cat << 'EOF' > bm2_read.py
import asyncio, sys, time
from bleak import BleakClient
from Crypto.Cipher import AES

# ==========================================
# EASY CONFIGURATION
# ==========================================
DEFAULT_ADDR = "D4:36:39:CD:45:28"
DEFAULT_SAG  = 0.08   # Drop in Volts needed to trigger [LOAD SAG] (e.g. 0.06 to 0.15)
CHARGING_V   = 13.20  # Above this voltage = [CHARGING]

# 12V AGM resting voltage curve: (Volts, SoC %)
AGM_CURVE = [
    (12.80, 100), (12.65, 90), (12.50, 80), (12.40, 70),
    (12.30, 60),  (12.20, 50), (12.06, 40), (11.90, 30),
    (11.75, 20),  (11.58, 10), (10.50, 0)
]
# ==========================================

KEY = b"leagend\xff\xfe1882466"
CHAR_UUID = "0000fff4-0000-1000-8000-00805f9b34fb"

addr = DEFAULT_ADDR if (len(sys.argv) < 2 or sys.argv[1].lower() == "default") else sys.argv[1]
sag_threshold = float(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_SAG
resting_v = None

def volts_to_soc(v):
    if v >= AGM_CURVE[0][0]: return 100.0
    if v <= AGM_CURVE[-1][0]: return 0.0
    for i in range(len(AGM_CURVE) - 1):
        v_hi, soc_hi = AGM_CURVE[i]
        v_lo, soc_lo = AGM_CURVE[i + 1]
        if v_lo <= v <= v_hi:
            return soc_lo + (v - v_lo) / (v_hi - v_lo) * (soc_hi - soc_lo)
    return 0.0

def on_notify(_, data):
    global resting_v
    dec = AES.new(KEY, AES.MODE_CBC, bytes(16)).decrypt(bytes(data))
    volts = (((dec[1] << 8) | dec[2]) >> 4) / 100.0

    if resting_v is None:
        resting_v = volts

    # 1. Active charging
    if volts > CHARGING_V:
        state = "CHARGING"
        resting_v = None
        soc = min(99.0, volts_to_soc(volts - 0.8))

    # 2. Load sag (>= threshold below locked resting voltage)
    elif (resting_v - volts) >= (sag_threshold - 1e-6):
        state = "LOAD SAG"
        resting_v -= 0.00003  # Slow ~0.10V/hr drift to reflect real power used
        soc = volts_to_soc(resting_v)

    # 3. Resting or tiny draw
    else:
        state = "RESTING "
        if volts > resting_v:
            # Voltage bounced back after load ended -> recover smoothly
            resting_v = (resting_v * 0.85) + (volts * 0.15)
        else:
            # Very slow downward tracking so 5-10s USB-C PD ramps still trigger sag
            resting_v = (resting_v * 0.995) + (volts * 0.005)
        soc = volts_to_soc(resting_v)

    print(f"\r[{time.strftime('%H:%M:%S')}] {volts:.2f} V | ~{soc:5.1f}% [{state}] (ref {resting_v or volts:.2f}V)   ", end="", flush=True)

async def main():
    print(f"Sag threshold: {sag_threshold:.2f}V (override with: ./run_bm2.sh default 0.10)")
    while True:
        try:
            print(f"Connecting to {addr}... (Ctrl+C to stop)")
            async with BleakClient(addr) as client:
                await client.start_notify(CHAR_UUID, on_notify)
                while client.is_connected:
                    await asyncio.sleep(1)
        except KeyboardInterrupt:
            break
        except Exception as e:
            print(f"\nDisconnected ({e}) - retrying in 3s...", flush=True)
            await asyncio.sleep(3)

if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\nStopped.")
EOF

.venv/bin/python bm2_read.py "$@"
