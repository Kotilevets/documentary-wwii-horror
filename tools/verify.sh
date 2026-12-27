#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for interpreter in python3 python; do
  if "$interpreter" -I -c 'import sys; sys.exit(sys.version_info < (3,10))' 2>/dev/null; then
    exec "$interpreter" -I tools/verify.py "$@"
  fi
done
echo "Python 3.10+ is required" >&2
exit 1
