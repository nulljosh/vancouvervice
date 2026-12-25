#!/bin/sh
# Pulls the latest "Web build" CI artifact into site/native/ (split for Cloudflare's 25 MB cap) and deploys the Worker.
set -e
cd "$(dirname "$0")/.."
RUN=${1:-$(gh run list -w "Web build" -b main -s success -L 1 --json databaseId -q '.[0].databaseId')}
TMP=$(mktemp -d); gh run download "$RUN" -n web-build -D "$TMP"
OUT=site/native; rm -rf "${OUT:?}"; mkdir -p "$OUT"
cp -R "$TMP"/. "$OUT"/; rm -f "$OUT"/*.import
# Cloudflare takes files up to 25 MB: bigger ones go up as 20 MB parts, and worker.js joins them again.
for f in index.wasm index.pck; do
  [ "$(wc -c < "$OUT/$f")" -gt 24000000 ] || continue
  split -b 20m -a 1 "$OUT/$f" "$OUT/$f.part"; rm "$OUT/$f"
done
for f in "$OUT"/*.part?; do [ -f "$f" ] || continue; n="${f##*.part}"; i=$(printf '%d' "'$n"); mv "$f" "${f%.part?}.part$((i - 97))"; done
grep -o 'var V = "[^"]*"' "$OUT/boot.js"  # the build's version: boot.js asks for every big file by it
rm -rf "${TMP:?}"; ls -la "$OUT"
npx -y wrangler deploy
# Play has to work on the live site, not just upload: the page, the engine and the data must all be there, at the
# new address and the old one. Looked up over HTTPS, not by this Mac: it remembers "no such address" for a new one for an hour.
live() { curl -s -m 60 --doh-url https://cloudflare-dns.com/dns-query -r 0-99 -o /dev/null -w '%{http_code}' "https://$1.jaybulb.com/native/$2"; }
for h in crimecouver vancouvervice; do for f in "" index.js index.wasm "index.pck?v=$V"; do
  for try in 1 2 3 4 5 6 7 8 9 10; do c=$(live $h "$f"); case "$c" in 200|206) break;; esac; sleep 30; done  # a new address waits a few minutes for its certificate
  case "$c" in 200|206) echo "live $h /native/$f $c";; *) echo "BROKEN: $h /native/$f answers $c"; exit 1;; esac; done; done
gh workflow run webproof.yml && echo "web proof started"
