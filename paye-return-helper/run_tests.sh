#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Running backend tests..."
if [ -x "$ROOT_DIR/backend/.venv/bin/pytest" ]; then
  (cd "$ROOT_DIR/backend" && .venv/bin/pytest -v)
elif [ -x "$ROOT_DIR/backend/.venv/Scripts/pytest.exe" ]; then
  (cd "$ROOT_DIR/backend" && .venv/Scripts/pytest.exe -v)
else
  (cd "$ROOT_DIR/backend" && pytest -v)
fi

if command -v flutter >/dev/null 2>&1; then
  echo ""
  echo "==> Running Flutter tests..."
  (cd "$ROOT_DIR/mobile" && flutter test)
else
  echo ""
  echo "Skipping Flutter tests because 'flutter' is not installed in PATH on this machine."
fi
