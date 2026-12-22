#!/bin/sh
# Every API test, each on databases of its own. BLOKCTL is the binary to test (default: blokctl).
set -eu
cd "$(dirname "$0")/.."
for file in tests/*.test.ts; do
  echo "== $file"
  if grep -q '"bun:test"' "$file"; then bun test "./$file"; else bun "$file"; fi
done
