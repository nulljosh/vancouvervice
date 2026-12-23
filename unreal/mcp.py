"""Tiny client for the Unreal MCP on :18000. Usage: mcp.py <method> [json-params] [runs]
With runs, repeats the call and prints its latency to stderr (read-only calls only). MCP_URL points it at another server."""
import json, os, statistics, sys, time, urllib.request
U = os.environ.get("MCP_URL", "http://127.0.0.1:18000/mcp")
H = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}

def post(body, sid=None):
    h = dict(H, **({"Mcp-Session-Id": sid} if sid else {}))
    r = urllib.request.urlopen(urllib.request.Request(U, json.dumps(body).encode(), h), timeout=300)
    txt = r.read().decode()
    if "data:" in txt: txt = txt.split("data:")[-1]
    return r.headers.get("Mcp-Session-Id"), (json.loads(txt) if txt.strip() else None)

sid, _ = post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "cc", "version": "1"}}})
post({"jsonrpc": "2.0", "method": "notifications/initialized"}, sid)
runs = int(sys.argv[3]) if len(sys.argv) > 3 else 1
ms = []
for i in range(runs):
    t = time.perf_counter()
    _, res = post({"jsonrpc": "2.0", "id": 2 + i, "method": sys.argv[1], "params": json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}}, sid)
    ms.append((time.perf_counter() - t) * 1000)
    if runs > 1 and ("error" in res or res.get("result", {}).get("isError")): sys.exit(f"call failed, not timed: {json.dumps(res)[:2000]}")
if runs > 1: print(f"{runs} runs: median {statistics.median(ms):.0f} ms, min {min(ms):.0f}, max {max(ms):.0f}", file=sys.stderr)
res = res.get("result", res)
for c in res.get("content", []) if isinstance(res, dict) else []:
    print(c.get("text", c)); break
else:
    print(json.dumps(res, indent=1)[:6000])
