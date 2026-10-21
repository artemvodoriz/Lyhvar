#!/bin/bash
# Lyhvar Local Launcher for macOS

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Check if server is already running on port 8080
if lsof -Pi :8080 -sTCP:LISTEN -t >/dev/null ; then
    echo "Лихвар сервер вже запущено на порту 8080."
else
    echo "Запуск сервера Лихвар..."
    nohup dart run bin/server.dart >/dev/null 2>&1 &
    sleep 2
fi

# Open in Google Chrome in standalone App mode if Chrome is installed
if [ -d "/Applications/Google Chrome.app" ]; then
    open -na "Google Chrome" --args --app="http://localhost:8080" --window-size=480,850
else
    open "http://localhost:8080"
fi

echo "Лихвар відкрито!"
