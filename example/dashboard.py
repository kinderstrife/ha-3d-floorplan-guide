#!/usr/bin/env python3
"""Turn home.png + pins.json + config.json into a Home Assistant floorplan dashboard.

  python3 example/dashboard.py --config example/config.json --render out            # preview only, no network
  HA_URL=http://homeassistant.local:8123 HA_TOKEN=... \
      uv run --with websocket-client example/dashboard.py --config my-home/config.json --render out --deploy

--deploy touches one dashboard only (config "dashboard"). It backs that dashboard up first and, if it
already exists, asks for --replace. Built-in cards only: no HACS, nothing in /config/www.
"""
import argparse, base64, html, json, os, sys, time
from pathlib import Path

ap = argparse.ArgumentParser()
ap.add_argument("--config", type=Path, required=True)
ap.add_argument("--render", type=Path, required=True)
ap.add_argument("--deploy", action="store_true")
ap.add_argument("--replace", action="store_true")
a = ap.parse_args()
cfg = json.loads(a.config.read_text())
render = json.loads((a.render / "pins.json").read_text())
PNG_W, PNG_H = render["size"]
CW, CH, L, R = 1600, 900, 44, 1556          # canvas units; everything lines up to L and R
HEAD, ROW = 46, 49
INK, DIM = "#f1f3f6", "#b4bbc8"


def png():
    return "data:image/png;base64," + base64.b64encode((a.render / "home.png").read_bytes()).decode()


def px(v): return f"{v / CW * 100:.3f}%"
def py(v): return f"{v / CH * 100:.3f}%"


def icon(e, x, y, ico=None, title="", tap="more-info", scale=1.0, **style):
    d = {"type": "state-icon", "entity": e, "title": title, "tap_action": {"action": tap}, "hold_action": {"action": "more-info"},
         "style": {"left": x, "top": y, "transform": f"translate(-50%,-50%) scale({scale})", "--state-icon-color": INK, **style}}
    return {**d, "icon": ico} if ico else d


def label(e, x, y, size, color=INK, align="left", under=False, **kw):
    # HA pads state labels by 8px; `under` cancels that so text lines up with the name above it
    tr = "translate(-100%,-50%)" if align == "right" else f"translate({'-8px' if under else '0'},-50%)"
    return {"type": "state-label", "entity": e, **kw,
            "style": {"left": x, "top": y, "color": color, "font-size": f"{size}vw", "white-space": "nowrap", "transform": tr}}


def people_x(k): return 660 + k * 180


def backdrop():
    """Panels, headings and names are one SVG background; HA lays the live values on top."""
    def t(x, y, s, txt, fill=INK, w=400, sp=0):
        return f'<text x="{x}" y="{y}" font-size="{s}" fill="{fill}" font-weight="{w}" letter-spacing="{sp}">{html.escape(txt)}</text>'
    o = ['<defs><radialGradient id="g" cx=".5" cy=".5" r=".75"><stop offset="0" stop-color="#474e5d"/><stop offset="1" stop-color="#333945"/></radialGradient></defs>',
         f'<rect width="{CW}" height="{CH}" fill="url(#g)"/><path d="M{L} 118H{R}" stroke="#fff" stroke-opacity=".14"/>', t(L + 62, 58, 25, "Home", INK, 500)]
    for p in cfg["panels"]:
        x, y, w = p["x"], p["y"], p["w"]
        o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{HEAD + ROW * len(p["rows"]) + 4}" rx="14" fill="#20242d" fill-opacity=".5" stroke="#fff" stroke-opacity=".1"/>')
        o.append(t(x + 20, y + 31, 15, p["title"].upper(), DIM, 600, 1.6))
        for k, row in enumerate(p["rows"]):
            o.append(f'<path d="M{x + 20} {y + HEAD + ROW * k}h{w - 40}" stroke="#fff" stroke-opacity=".09"/>')
            o.append(t(x + 64, y + HEAD + ROW * k + 32, 20, row["name"]))
    o += [t(people_x(k) + 34, 58, 20, p["name"], INK, 500) for k, p in enumerate(cfg["people"])]
    s = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {CW} {CH}" width="{CW}" height="{CH}" font-family="Roboto, system-ui, sans-serif">{"".join(o)}</svg>'
    return "data:image/svg+xml;base64," + base64.b64encode(s.encode()).decode()


def house(url, left, top, width):
    """The PNG and its pins. left/top/width are % of the canvas."""
    h = width / 100 * CW * PNG_H / PNG_W / CH * 100
    out = [{"type": "image", "image": url, "tap_action": {"action": "none"}, "style": {
        "left": f"{left + width / 2}%", "top": f"{top + h / 2:.2f}%", "width": f"{width}%", "pointer-events": "none",
        "filter": "drop-shadow(0 14px 18px rgba(0,0,0,.45))"}}]
    for name, p in cfg["pins"].items():
        at = render["pins"][name]
        out.append(icon(p["entity"], f"{left + at['left'] / 100 * width:.2f}%", f"{top + at['top'] / 100 * h:.2f}%", p.get("icon"), p["name"], p.get("tap", "more-info"),
                        **{"border-radius": "50%", "background": "rgba(9,20,24,.72)", "border": "1.5px solid rgba(63,231,215,.85)", "padding": "2px"}))
    return out


def canvas(url):
    E = [icon("zone.home", px(L + 24), py(62), "mdi:home", "Home", scale=1.5), label("zone.home", px(L + 62), py(82), 1.05, DIM, under=True, suffix=" at home")]
    if cfg.get("clock"):
        E += [label("sensor.time", px(300), py(62), 2.3), label("sensor.date", px(434), py(64), 1.05, DIM)]
    for k, p in enumerate(cfg["people"]):
        E += [icon(p["entity"], px(people_x(k)), py(62), p.get("icon"), p["name"]), label(p["entity"], px(people_x(k) + 34), py(82), 1.05, DIM, under=True)]
    w = cfg["weather"]
    E += [{**icon(w, px(1262), py(62), None, "Weather", scale=1.7), "state_color": False}, label(w, px(1308), py(62), 2.3, attribute="temperature", suffix="°"),
          label(w, px(R), py(50), 1.05, align="right"), label(w, px(R), py(80), 1.05, DIM, "right", attribute="humidity", suffix=" % humidity")]
    E += house(url, 17, 17, 66)
    for p in cfg["panels"]:
        for k, r in enumerate(p["rows"]):
            y = p["y"] + HEAD + ROW * (k + .5)
            E += [icon(r["entity"], px(p["x"] + 36), py(y), r.get("icon"), r["name"], r.get("tap", "more-info")),
                  label(r["entity"], px(p["x"] + p["w"] - 20), py(y), 1.1, "#dfe4ec", "right")]
    return {"type": "picture-elements", "image": backdrop(), "elements": E}


def view(url):
    on = lambda c, q: {**c, "visibility": [{"condition": "screen", "media_query": q}]}
    tiles = [{"type": "tile", "entity": r["entity"], "name": r["name"], **({"icon": r["icon"]} if r.get("icon") else {})} for p in cfg["panels"] for r in p["rows"]]
    phone = [{"type": "picture", "image": url}, {"type": "weather-forecast", "entity": cfg["weather"], "forecast_type": "daily"}, *tiles,
             {"type": "glance", "entities": [p["entity"] for p in cfg["people"]]}]
    return {"title": "Home", "path": "home", "icon": "mdi:home-heart", "type": "panel", "cards": [{"type": "vertical-stack", "cards": [
        on(canvas(url), "(min-width: 1200px)"), *[on(c, "(max-width: 1199px)") for c in phone]]}]}


def entities(x):
    if isinstance(x, dict):
        for k, v in x.items():
            if k == "entity": yield v
            elif k == "entities": yield from v
            else: yield from entities(v)
    elif isinstance(x, list):
        for v in x: yield from entities(v)


def preview():
    S = cfg.get("demo_states", {})
    def mdi(e, ico):
        name = ico or ("mdi:weather-partly-cloudy" if e == cfg["weather"] else "mdi:help-circle")
        tint = "filter:invert(74%) sepia(78%) saturate(900%) hue-rotate(358deg)" if e.startswith("light.") and S.get(e) == "on" else "filter:invert(1)"
        return f'<img width=24 height=24 style="{tint}" src="https://cdn.jsdelivr.net/npm/@mdi/svg@7.4.47/svg/{name[4:]}.svg">'
    card, out = canvas("home.png"), ""
    for e in card["elements"]:
        st = html.escape(";".join(f"{k}:{v}" for k, v in e["style"].items()))
        if e["type"] == "image":
            out += f'<img class=e src="{e["image"]}" style="{st};transform:translate(-50%,-50%)">'
        elif e["type"] == "state-label":
            v = S.get(e["entity"] + ("#" + e["attribute"] if "attribute" in e else ""), "?")
            v = {"not_home": "Away", "partlycloudy": "Partly cloudy"}.get(v, v[:1].upper() + v[1:])
            out += f'<div class="e l" style="{st}">{html.escape(v + e.get("suffix", ""))}</div>'
        else:
            out += f'<div class=e style="{st}"><span class=b>{mdi(e["entity"], e.get("icon"))}</span></div>'
    (a.render / "preview.html").write_text(f'<!doctype html><meta charset=utf-8><title>Floorplan preview</title><style>body{{margin:0;background:#111;font:15px Roboto,system-ui}}'
        f'.c{{position:relative;overflow:hidden}}.c>img:first-child{{display:block;width:100%}}.e{{position:absolute;line-height:1.4}}.l{{padding:8px}}.b{{display:grid;place-items:center;width:40px;height:40px}}</style>'
        f'<div class=c><img src="{card["image"]}">{out}</div>')
    print("preview:", a.render / "preview.html")


def deploy():
    import websocket
    url, token = os.environ.get("HA_URL", "").rstrip("/"), os.environ.get("HA_TOKEN", "")
    if not url or not token:
        sys.exit("Set HA_URL and HA_TOKEN in the environment (never in a file you commit).")
    ws = websocket.create_connection(url.replace("http", "ws", 1) + "/api/websocket", timeout=60)
    ws.recv()
    ws.send(json.dumps({"type": "auth", "access_token": token}))
    if json.loads(ws.recv())["type"] != "auth_ok":
        sys.exit("Home Assistant rejected the token. Is HA_URL really your own server?")
    n = 0

    def call(ok=True, **k):
        nonlocal n
        n += 1
        ws.send(json.dumps({"id": n, **k}))
        while True:
            m = json.loads(ws.recv())
            if m.get("id") == n and m.get("type") == "result":
                return m.get("result") if m["success"] or not ok else sys.exit(str(m.get("error")))

    path, config = cfg["dashboard"], {"views": [view(png())]}
    if len(json.dumps(config)) > 3_000_000:
        sys.exit("Over 3 MB. Home Assistant limits message size: use a smaller PNG.")
    missing = set(entities(config)) - {s["entity_id"] for s in call(type="get_states")}
    if missing:
        sys.exit(f"These are not in Home Assistant: {sorted(missing)}")
    if any(d["url_path"] == path for d in call(type="lovelace/dashboards/list")):
        if not a.replace:
            sys.exit(f"Dashboard '{path}' already exists. Pass --replace to overwrite it (a backup is saved).")
        old = call(ok=False, type="lovelace/config", url_path=path)
        if old:
            f = Path("backups") / f"{path}-{time.strftime('%Y%m%d-%H%M%S')}.json"
            f.parent.mkdir(exist_ok=True)
            f.write_text(json.dumps(old))
            f.chmod(0o600)
            print("backup:", f)
    else:
        call(type="lovelace/dashboards/create", url_path=path, title="Floorplan", icon="mdi:home-floor-1", show_in_sidebar=True, require_admin=False, mode="storage")
    call(type="lovelace/config/save", url_path=path, config=config)
    print("saved and read back identical:", call(type="lovelace/config", url_path=path) == config)


deploy() if a.deploy else preview()
