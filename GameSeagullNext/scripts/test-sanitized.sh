#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/final-audit artifacts
# LeakSanitizer cannot run in the ptraced development host. These checks cover
# address bounds and undefined behavior, not a device memory/leak profile.
export ASAN_OPTIONS=detect_leaks=0
export UBSAN_OPTIONS=halt_on_error=1
for test_name in test_core stress_core; do
  "${CXX:-g++}" -std=c++17 -g -O1 -fsanitize=address,undefined -fno-omit-frame-pointer core/*.cpp "tests/${test_name}.cpp" -o "build/final-audit/${test_name}-sanitized"
  "build/final-audit/${test_name}-sanitized" > "artifacts/audit-${test_name}-sanitized.txt" 2> "artifacts/audit-${test_name}-diagnostics.txt"
done
printf 'AddressSanitizer and UndefinedBehaviorSanitizer checks completed. Leak checks excluded on this host.\n'
