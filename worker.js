// Crimecouver: static site plus one shared online world (/ws), a single Durable Object everyone joins.
export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname === "/ws") {
      if (req.headers.get("Upgrade") !== "websocket") return new Response("websocket only", { status: 426 });
      return env.WORLD.get(env.WORLD.idFromName("vancouver")).fetch(req);
    }
    // The native game in the browser (/native/): its engine and data files are over the 25 MB asset cap, so they
    // ship as numbered 20 MB parts and get stitched back into one stream here.
    const big = url.pathname.match(/^\/native\/(index\.(?:wasm|pck))$/);
    if (big) return (big[1] === "index.wasm" && await squeezed(req, env, url)) || stitch(env, url, big[1]);
    if (url.pathname.endsWith(".mp4") && req.headers.has("range")) return film(req, env);
    return env.ASSETS.fetch(req);
  },
};

// Asked for by version (?v=, tools/web_boot.js), a file never changes: browsers keep it.
const keep = (url) => (url.searchParams.has("v") ? "public, max-age=31536000, immutable" : "public, max-age=3600");

// The engine, compressed as far as it goes when it was built (8 MB of 39), for every browser that takes Brotli.
async function squeezed(req, env, url) {
  if (!/\bbr\b/.test(req.cf?.clientAcceptEncoding ?? req.headers.get("accept-encoding") ?? "")) return null;
  const r = await env.ASSETS.fetch(new URL("/native/index.wasm.br", url));
  if (!r.ok) return null;
  return new Response(r.body, { encodeBody: "manual", headers: { "content-type": "application/wasm", "content-encoding": "br", "cache-control": keep(url), vary: "accept-encoding" } });
}

async function stitch(env, url, name) {
  const parts = [];
  for (let i = 0; ; i++) {
    const r = await env.ASSETS.fetch(new URL(`/native/${name}.part${i}`, url));
    if (!r.ok) break;
    parts.push(r);
  }
  if (!parts.length) return new Response("not found", { status: 404 });
  const size = parts.reduce((n, r) => n + Number(r.headers.get("content-length") || 0), 0);
  const { readable, writable } = new TransformStream();
  (async () => { for (const r of parts) await r.body.pipeTo(writable, { preventClose: true }); await writable.close(); })();
  const h = { "content-type": name.endsWith(".wasm") ? "application/wasm" : "application/octet-stream", "cache-control": keep(url) };
  if (size) h["content-length"] = String(size);
  return new Response(readable, { headers: h });
}

export class World {
  constructor(state) { this.state = state; }
  async fetch() {
    const [client, server] = Object.values(new WebSocketPair());
    const id = crypto.randomUUID().slice(0, 8);
    this.state.acceptWebSocket(server, [id]);
    server.send(JSON.stringify({ t: "hello", id, players: this.state.getWebSockets().length }));
    return new Response(null, { status: 101, webSocket: client });
  }
  // ponytail: relay-only, no server-side validation of positions; add sanity checks if people start cheating
  webSocketMessage(ws, msg) {
    if (typeof msg !== "string" || msg.length > 300) return;
    let s; try { s = JSON.parse(msg); } catch { return; }
    const [id] = this.state.getTags(ws);
    const out = JSON.stringify({ t: "p", id, x: +s.x || 0, z: +s.z || 0, a: +s.a || 0, d: !!s.d, n: String(s.n || "").slice(0, 16) });
    for (const other of this.state.getWebSockets()) if (other !== ws) try { other.send(out); } catch {}
  }
  webSocketClose(ws) { this.leave(ws); }
  webSocketError(ws) { this.leave(ws); }
  leave(ws) { const [id] = this.state.getTags(ws); const out = JSON.stringify({ t: "bye", id }); for (const o of this.state.getWebSockets()) if (o !== ws) try { o.send(out); } catch {} }
}

// Safari plays and skips through a film by asking for pieces of it; the asset server only ever sends the whole file.
async function film(req, env) {
  const want = /^bytes=(\d*)-(\d*)$/.exec(req.headers.get("range"));
  const r = await env.ASSETS.fetch(new Request(req.url));
  if (!r.ok || !want || !(want[1] || want[2])) return r;
  const all = await r.arrayBuffer(), size = all.byteLength;
  const from = want[1] ? +want[1] : Math.max(0, size - +want[2]), to = want[1] && want[2] ? Math.min(+want[2], size - 1) : size - 1;
  const headers = new Headers(r.headers); headers.set("accept-ranges", "bytes"); headers.delete("content-length");
  if (from > to) { headers.set("content-range", `bytes */${size}`); return new Response(null, { status: 416, headers }); }
  headers.set("content-range", `bytes ${from}-${to}/${size}`);
  return new Response(all.slice(from, to + 1), { status: 206, headers });
}
