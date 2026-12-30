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
from bleak import BleakScanner, BleakClient
from Crypto.Cipher import AES

KEY = b"leagend\xff\xfe1882466"
CHAR_UUID = "0000fff4-0000-1000-8000-00805f9b34fb"
DEFAULT_ADDR = "D4:36:39:CD:45:28"

def on_notify(_, data):
    dec = AES.new(KEY, AES.MODE_CBC, bytes(16)).decrypt(bytes(data))
    volts = (((dec[1] << 8) | dec[2]) >> 4) / 100.0
    print(f"\r[{time.strftime('%H:%M:%S')}] Battery Voltage: {volts:.2f} V   ", end="", flush=True)

async def main():
    addr = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_ADDR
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
