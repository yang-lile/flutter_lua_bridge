#!/usr/bin/env bash
# Builds the documentation site: the English book into docs/book/, then the
# Chinese one into docs/book/zh/. The order matters: building the English
# book empties docs/book/, the Chinese edition included.
#
#   ./tool/build_docs.sh          # build
#   ./tool/build_docs.sh serve    # build, then serve both on http://localhost:3000
set -euo pipefail
cd "$(dirname "$0")/.."
mdbook build docs
mdbook build docs/zh
if [[ "${1:-}" == serve ]]; then
  exec python3 -m http.server -d docs/book 3000
fi
