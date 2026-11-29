#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build artifacts
swiftc ios/Shared/CaptureMotionGate.swift ios/App/Models.swift tests/presentation/main.swift -o build/test-presentation
./build/test-presentation | tee artifacts/presentation-tests.txt
