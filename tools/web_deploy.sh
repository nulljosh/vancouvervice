#!/bin/sh
# Pulls the latest "Web build" CI artifact into site/native/ (split for Cloudflare's 25 MB cap) and deploys the Worker.
set -e
cd "$(dirname "$0")/.."
RUN=${1:-$(gh run list -w "Web build" -b main -s success -L 1 --json databaseId -q '.[0].databaseId')}
TMP=$(mktemp -d); gh run download "$RUN" -n web-build -D "$TMP"
OUT=site/native; rm -rf "${OUT:?}"; mkdir -p "$OUT"
for f in "$TMP"/*; do case "$f" in *.wasm|*.pck|*.import) ;; *) cp "$f" "$OUT/";; esac; done
for f in index.wasm index.pck; do split -b 20m -a 1 "$TMP/$f" "$OUT/$f.part"; done
for f in "$OUT"/*.part?; do n="${f##*.part}"; i=$(printf '%d' "'$n"); mv "$f" "${f%.part?}.part$((i - 97))"; done
# Cloudflare's edge keeps /native/index.pck for an hour: a versioned name makes every deploy load at once.
V=$(gh run view "$RUN" --json headSha -q '.headSha[:7]')
sed -i '' "s/\"executable\":\"index\"/\"executable\":\"index\",\"mainPack\":\"index.pck?v=$V\"/" "$OUT/index.html"
grep -o '"mainPack":"[^"]*"' "$OUT/index.html"
rm -rf "${TMP:?}"; ls -la "$OUT"
npx -y wrangler deploy
gh workflow run webproof.yml && echo "web proof started"
