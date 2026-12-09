#!/usr/bin/env bash
# Render newrelic-export/docs_markdown/*.md to HTML using pandoc and the DMA template.
#
# Usage:
#   ./build-docs.sh                        # render all markdown files into docs_html/
#   ./build-docs.sh README-NEWRELIC.md     # render a single file
#   ./build-docs.sh --out _site            # render the whole site into _site/ (GitHub Pages)
#
# The output directory also gets the screenshots (docs_markdown/img/) and the DMA logo,
# so it can be served as it is.
#
# Requires: pandoc (brew install pandoc / apt-get install pandoc)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/newrelic-export/docs_markdown"
ASSETS="$ROOT/newrelic-export/docs_html"
TPL="$ASSETS/html-template.html"
FILTER="$ASSETS/md-links.lua"
DST="$ASSETS"

if [[ "${1:-}" == "--out" ]]; then
    [[ -n "${2:-}" ]] || { echo "ERROR: --out needs a directory" >&2; exit 1; }
    mkdir -p "$2"
    DST="$(cd "$2" && pwd)"
    shift 2
fi

[[ -d "$SRC" ]] || { echo "ERROR: source dir not found: $SRC" >&2; exit 1; }
[[ -f "$TPL" ]] || { echo "ERROR: template not found: $TPL" >&2; exit 1; }
command -v pandoc >/dev/null 2>&1 || {
    echo "ERROR: pandoc not installed." >&2
    echo "  Install: brew install pandoc (macOS) or apt-get install pandoc (Linux)" >&2
    exit 1
}

# The version badge shows the export script version from the README header.
version="$(grep -m1 '^\*\*Version\*\*:' "$ROOT/README.md" | sed 's/^\*\*Version\*\*: *//' || true)"

# If a specific filename is passed, render only that file
if [[ $# -gt 0 ]]; then
    targets=("$SRC/$1")
else
    targets=("$SRC"/*.md)
fi

count=0
for md in "${targets[@]}"; do
    [[ -f "$md" ]] || { echo "WARN: not found, skipping: $md" >&2; continue; }
    name="$(basename "$md" .md)"
    out="$DST/${name}.html"
    # Pull title from the first H1 line (strip leading '# ')
    title="$(grep -m1 '^# ' "$md" | sed 's/^# *//' || echo "$name")"

    # gfm: the docs are written for GitHub, and its heading ids keep the
    # leading numbers that the walkthroughs' in-page links use (#1-get-ready).
    pandoc "$md" \
        --standalone \
        --template "$TPL" \
        --lua-filter "$FILTER" \
        --metadata title="$title" \
        --metadata version="$version" \
        --from gfm \
        --to html5 \
        -o "$out"

    echo "  ✓ $name.html"
    count=$((count + 1))
done

# Screenshots and the logo, so the output directory is complete on its own
if [[ -d "$SRC/img" ]]; then
    rm -rf "$DST/img"
    cp -R "$SRC/img" "$DST/img"
fi
if [[ "$DST" != "$ASSETS" ]]; then
    cp "$ASSETS/dma-symbol.png" "$DST/"
fi

echo ""
echo "Rendered $count file(s) to $DST/"
