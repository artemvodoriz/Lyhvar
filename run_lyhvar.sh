#!/bin/bash
# Калита Local Launcher for macOS

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Restart server to ensure latest code and models are active
EXISTING_PID=$(lsof -Pi :8080 -sTCP:LISTEN -t)
if [ -n "$EXISTING_PID" ]; then
    echo "Перезапуск сервера Калита (PID $EXISTING_PID)..."
    kill -9 $EXISTING_PID 2>/dev/null
    sleep 1
fi

echo "Запуск сервера Калита на http://localhost:8080..."
nohup dart run bin/server.dart >/dev/null 2>&1 &
sleep 2

# Open in Google Chrome in standalone App mode if Chrome is installed
if [ -d "/Applications/Google Chrome.app" ]; then
    open -na "Google Chrome" --args --app="http://localhost:8080" --window-size=480,850
else
    open "http://localhost:8080"
fi

echo "Калита відкрито!"
