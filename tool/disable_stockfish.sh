#!/usr/bin/env bash
# Removes the native Stockfish plugin and keeps the built-in engine only.
set -euo pipefail
cd "$(dirname "$0")/.."
cp tool/stockfish_stub.dart.txt lib/ai/stockfish_adapter.dart
sed -i '/^  stockfish:/d' pubspec.yaml
echo "Stockfish plugin disabled. Run: flutter pub get"
