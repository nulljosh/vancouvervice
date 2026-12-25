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
# Play has to work on the live site, not just upload: the page, the engine and the data must all be there.
for f in "" index.js index.wasm "index.pck?v=$V"; do
  c=$(curl -s -m 60 -r 0-99 -o /dev/null -w '%{http_code}' "https://vancouvervice.jaybulb.com/native/$f")
  case "$c" in 200|206) echo "live /native/$f $c";; *) echo "BROKEN: /native/$f answers $c"; exit 1;; esac; done
gh workflow run webproof.yml && echo "web proof started"
