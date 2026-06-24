#!/usr/bin/env python3
"""
app.py — Elysium world-database web viewer.

Zero dependencies: uses only the Python standard library (http.server + sqlite3).
Browse and search your whole world in the browser.

Run:
    python3 build_db.py        # build elysium.db first (once)
    python3 app.py             # then open http://localhost:8000

Options:
    python3 app.py --port 9000
    python3 app.py --db path/to/other.db
"""
import argparse
import html
import mimetypes
import os
import sqlite3
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(ROOT, "elysium.db")

# Each "category" the viewer knows how to render: table -> display metadata.
# `card` fields show on list pages; everything else shows on the detail page.
CATEGORIES = {
    "regions":       {"label": "Regions",       "icon": "🗺️", "card": ["kind", "climate"]},
    "locations":     {"label": "Locations",     "icon": "🏰", "card": ["kind", "population"]},
    "species":       {"label": "Species",       "icon": "🧬", "card": ["lifespan"]},
    "factions":      {"label": "Factions",      "icon": "⚔️", "card": ["kind", "alignment"]},
    "characters":    {"label": "Characters",    "icon": "👤", "card": ["title", "status"]},
    "deities":       {"label": "Deities",       "icon": "✨", "card": ["category", "domain"]},
    "magic_systems": {"label": "Magic",         "icon": "🔮", "card": ["source"]},
    "items":         {"label": "Items",         "icon": "🗡️", "card": ["kind", "rarity"]},
    "events":        {"label": "Timeline",      "icon": "⏳", "card": ["era", "year_label"]},
}

PAGE = """<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} — Elysium</title>
<style>
  :root {{
    --bg:#14110f; --panel:#1e1a16; --panel2:#26211b; --ink:#e8ddc8;
    --muted:#9b8e76; --accent:#c9a14a; --accent2:#7c9c84; --line:#3a3128;
  }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; background:var(--bg); color:var(--ink);
    font:16px/1.6 "Iowan Old Style","Palatino Linotype",Georgia,serif; }}
  a {{ color:var(--accent); text-decoration:none; }}
  a:hover {{ text-decoration:underline; }}
  header {{ background:linear-gradient(180deg,#1f1a14,#14110f); border-bottom:1px solid var(--line);
    padding:18px 28px; display:flex; align-items:center; gap:18px; flex-wrap:wrap; }}
  header h1 {{ margin:0; font-size:26px; letter-spacing:2px; color:var(--accent); }}
  header h1 a {{ color:inherit; }}
  .tag {{ color:var(--muted); font-size:13px; letter-spacing:3px; text-transform:uppercase; }}
  form.search {{ margin-left:auto; }}
  form.search input {{ background:var(--panel2); border:1px solid var(--line); color:var(--ink);
    padding:8px 12px; border-radius:6px; min-width:220px; font-size:14px; }}
  nav.cats {{ display:flex; gap:8px; flex-wrap:wrap; padding:14px 28px; border-bottom:1px solid var(--line);
    background:var(--panel); }}
  nav.cats a {{ background:var(--panel2); border:1px solid var(--line); padding:6px 12px; border-radius:20px;
    font-size:14px; color:var(--ink); }}
  nav.cats a:hover {{ border-color:var(--accent); text-decoration:none; }}
  main {{ max-width:1000px; margin:0 auto; padding:28px; }}
  h2 {{ color:var(--accent); border-bottom:1px solid var(--line); padding-bottom:8px; }}
  .grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(240px,1fr)); gap:14px; }}
  .card {{ background:var(--panel); border:1px solid var(--line); border-radius:10px; padding:16px;
    transition:border-color .15s; }}
  .card:hover {{ border-color:var(--accent); }}
  .card h3 {{ margin:0 0 4px; font-size:18px; }}
  .card .meta {{ color:var(--accent2); font-size:13px; margin-bottom:6px; }}
  .card .sum {{ color:var(--muted); font-size:14px; }}
  .home-grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(200px,1fr)); gap:16px; }}
  .home-card {{ background:var(--panel); border:1px solid var(--line); border-radius:12px; padding:22px;
    text-align:center; }}
  .home-card:hover {{ border-color:var(--accent); }}
  .home-card .ico {{ font-size:34px; }}
  .home-card .n {{ font-size:30px; color:var(--accent); font-weight:bold; }}
  .home-card .l {{ color:var(--muted); letter-spacing:1px; text-transform:uppercase; font-size:13px; }}
  .detail {{ background:var(--panel); border:1px solid var(--line); border-radius:12px; padding:26px; }}
  .detail .title {{ font-size:30px; color:var(--accent); margin:0; }}
  .detail .subtitle {{ color:var(--accent2); margin:2px 0 18px; font-style:italic; }}
  .fields {{ display:grid; grid-template-columns:auto 1fr; gap:6px 18px; margin:18px 0; }}
  .fields dt {{ color:var(--muted); text-transform:uppercase; font-size:12px; letter-spacing:1px; padding-top:3px; }}
  .fields dd {{ margin:0; }}
  .desc {{ white-space:pre-wrap; border-top:1px solid var(--line); padding-top:18px; margin-top:8px; }}
  .rel {{ margin-top:22px; }}
  .rel h4 {{ color:var(--accent); margin-bottom:6px; }}
  .rel li {{ color:var(--ink); }}
  .empty {{ color:var(--muted); font-style:italic; padding:40px; text-align:center; }}
  .crumb {{ color:var(--muted); font-size:14px; margin-bottom:14px; }}
  footer {{ text-align:center; color:var(--muted); font-size:12px; padding:30px; }}
  nav.cats a.mapL {{ background:var(--accent); color:#1a1410; font-weight:bold; }}
  .mapwrap {{ position:relative; width:100%; max-width:1400px; margin:0 auto;
    border:1px solid var(--line); border-radius:10px; overflow:hidden; line-height:0; }}
  .mapwrap img {{ width:100%; display:block; }}
  .marker {{ position:absolute; transform:translate(-50%,-50%); width:14px; height:14px;
    border-radius:50%; border:2px solid #1a1410; cursor:pointer; z-index:2;
    box-shadow:0 0 0 2px rgba(0,0,0,.35); transition:transform .1s; }}
  .marker.loc {{ background:var(--accent); }}
  .marker.reg {{ background:var(--accent2); width:13px; height:13px; border-radius:3px;
    transform:translate(-50%,-50%) rotate(45deg); z-index:1; opacity:.85; }}
  .marker:hover {{ transform:translate(-50%,-50%) scale(1.45); z-index:5; }}
  .marker.reg:hover {{ transform:translate(-50%,-50%) rotate(45deg) scale(1.45); z-index:5; }}
  .marker .lab {{ position:absolute; left:50%; bottom:160%; transform:translateX(-50%);
    white-space:nowrap; background:rgba(20,17,15,.94); color:var(--ink); border:1px solid var(--line);
    padding:3px 8px; border-radius:5px; font-size:13px; line-height:1.3; opacity:0; pointer-events:none;
    transition:opacity .12s; }}
  .marker.reg .lab {{ transform:translateX(-50%) rotate(-45deg); }}
  .marker:hover .lab {{ opacity:1; }}
  .maplegend {{ text-align:center; color:var(--muted); font-size:14px; margin:14px 0 4px; }}
  .maplegend .dot {{ display:inline-block; width:11px; height:11px; border-radius:50%;
    background:var(--accent); border:1px solid #000; vertical-align:middle; margin:0 4px 0 14px; }}
  .maplegend .sq {{ display:inline-block; width:10px; height:10px; background:var(--accent2);
    border:1px solid #000; transform:rotate(45deg); vertical-align:middle; margin:0 6px 0 14px; }}
</style></head>
<body>
<header>
  <h1><a href="/">⚜ ELYSIUM</a></h1>
  <span class="tag">World Codex</span>
  <form class="search" action="/search"><input name="q" placeholder="Search the world…" value="{q}"></form>
</header>
<nav class="cats">{nav}</nav>
<main>{body}</main>
<footer>Elysium world database · built with SQLite · {count} entries catalogued</footer>
</body></html>"""


def esc(v):
    return html.escape("" if v is None else str(v))


class World:
    def __init__(self, db_path):
        self.db_path = db_path

    def conn(self):
        c = sqlite3.connect(self.db_path)
        c.row_factory = sqlite3.Row
        return c

    def counts(self):
        out = {}
        with self.conn() as c:
            for t in CATEGORIES:
                try:
                    out[t] = c.execute(f"SELECT COUNT(*) n FROM {t}").fetchone()["n"]
                except sqlite3.OperationalError:
                    out[t] = 0
        return out

    def list_rows(self, table):
        with self.conn() as c:
            return c.execute(f"SELECT * FROM {table} ORDER BY name COLLATE NOCASE").fetchall()

    def get_row(self, table, rid):
        with self.conn() as c:
            return c.execute(f"SELECT * FROM {table} WHERE id=?", (rid,)).fetchone()

    def map_markers(self):
        """Locations and regions that carry map coordinates, for the /map view."""
        out = []
        with self.conn() as c:
            for table in ("regions", "locations"):
                try:
                    rows = c.execute(
                        f"SELECT id, name, summary, map_x, map_y FROM {table} "
                        f"WHERE map_x IS NOT NULL AND map_y IS NOT NULL").fetchall()
                except sqlite3.OperationalError:
                    continue
                for r in rows:
                    out.append((table, r["id"], r["name"], r["summary"],
                                r["map_x"], r["map_y"]))
        return out

    def relationships(self, table, rid):
        with self.conn() as c:
            out = []
            for r in c.execute(
                "SELECT relation, to_type, to_id, notes FROM relationships WHERE from_type=? AND from_id=?",
                (table, rid)).fetchall():
                out.append(("out", r["relation"], r["to_type"], r["to_id"], r["notes"]))
            for r in c.execute(
                "SELECT relation, from_type, from_id, notes FROM relationships WHERE to_type=? AND to_id=?",
                (table, rid)).fetchall():
                out.append(("in", r["relation"], r["from_type"], r["from_id"], r["notes"]))
            return out

    def name_of(self, table, rid):
        if table not in CATEGORIES and table not in ("regions",):
            return f"{table}#{rid}"
        try:
            row = self.get_row(table, rid)
            return row["name"] if row else f"{table}#{rid}"
        except sqlite3.OperationalError:
            return f"{table}#{rid}"

    def search(self, q):
        like = f"%{q}%"
        results = []
        with self.conn() as c:
            for t in CATEGORIES:
                try:
                    rows = c.execute(
                        f"SELECT id,name,summary FROM {t} "
                        f"WHERE name LIKE ? OR summary LIKE ? OR description LIKE ? "
                        f"ORDER BY name COLLATE NOCASE", (like, like, like)).fetchall()
                    for r in rows:
                        results.append((t, r))
                except sqlite3.OperationalError:
                    pass
        return results


def nav_html():
    parts = ['<a class="mapL" href="/map">🗺️ Map</a>']
    parts += [f'<a href="/list?type={t}">{m["icon"]} {esc(m["label"])}</a>'
              for t, m in CATEGORIES.items()]
    return "".join(parts)


def render(world, title, body, q=""):
    total = sum(world.counts().values())
    return PAGE.format(title=esc(title), nav=nav_html(), body=body,
                       q=esc(q), count=total)


def page_home(world):
    counts = world.counts()
    if sum(counts.values()) == 0:
        body = ('<div class="empty">The codex is empty. Build the database with '
                '<code>python3 build_db.py</code> and add your lore, then refresh.</div>')
        return render(world, "Home", body)
    cards = []
    for t, m in CATEGORIES.items():
        cards.append(
            f'<a class="home-card" href="/list?type={t}">'
            f'<div class="ico">{m["icon"]}</div>'
            f'<div class="n">{counts[t]}</div>'
            f'<div class="l">{esc(m["label"])}</div></a>')
    body = ('<h2>The World of Elysium</h2>'
            f'<div class="home-grid">{"".join(cards)}</div>')
    return render(world, "Home", body)


MAP_IMAGE = "/static/aster-eve-map.jpg"


def page_map(world):
    markers = world.map_markers()
    if not markers:
        body = ('<h2>🗺️ The Continent of Aster Eve</h2>'
                '<div class="empty">No mapped places yet. Add map_x / map_y '
                'coordinates to regions and locations to pin them here.</div>')
        return render(world, "Map", body)
    pins = []
    for table, rid, name, summary, x, y in markers:
        cls = "reg" if table == "regions" else "loc"
        kind = "Region" if table == "regions" else "Location"
        lab = f'<span class="lab"><b>{esc(name)}</b>'
        if summary:
            lab += f'<br><span style="color:var(--muted)">{esc(summary)}</span>'
        lab += '</span>'
        pins.append(
            f'<a class="marker {cls}" style="left:{x}%;top:{y}%" '
            f'href="/entity?type={table}&id={rid}" title="{esc(name)} ({kind})">{lab}</a>')
    body = (
        '<h2>🗺️ The Continent of Aster Eve</h2>'
        '<div class="maplegend">'
        '<span class="dot"></span> cities &amp; settlements'
        '<span class="sq"></span> regions &amp; seas'
        ' &nbsp;·&nbsp; hover to name, click to open</div>'
        f'<div class="mapwrap"><img src="{MAP_IMAGE}" alt="Map of Aster Eve">'
        f'{"".join(pins)}</div>')
    return render(world, "Map", body)


def page_list(world, table):
    if table not in CATEGORIES:
        return render(world, "Unknown", '<div class="empty">Unknown category.</div>')
    meta = CATEGORIES[table]
    rows = world.list_rows(table)
    if not rows:
        body = (f'<h2>{meta["icon"]} {esc(meta["label"])}</h2>'
                '<div class="empty">Nothing here yet.</div>')
        return render(world, meta["label"], body)
    cards = []
    for r in rows:
        bits = []
        for f in meta["card"]:
            if f in r.keys() and r[f] not in (None, ""):
                bits.append(esc(r[f]))
        meta_line = " · ".join(bits)
        cards.append(
            f'<a class="card" href="/entity?type={table}&id={r["id"]}">'
            f'<h3>{esc(r["name"])}</h3>'
            + (f'<div class="meta">{meta_line}</div>' if meta_line else "")
            + (f'<div class="sum">{esc(r["summary"])}</div>' if ("summary" in r.keys() and r["summary"]) else "")
            + '</a>')
    body = (f'<h2>{meta["icon"]} {esc(meta["label"])} '
            f'<span class="tag">({len(rows)})</span></h2>'
            f'<div class="grid">{"".join(cards)}</div>')
    return render(world, meta["label"], body)


SKIP_FIELDS = {"id", "name", "title", "summary", "description", "created_at",
               "sort_year"}


def page_entity(world, table, rid):
    if table not in CATEGORIES:
        return render(world, "Unknown", '<div class="empty">Unknown category.</div>')
    row = world.get_row(table, rid)
    meta = CATEGORIES[table]
    if not row:
        return render(world, "Not found", '<div class="empty">No such entry.</div>')
    fk_targets = {  # column -> table it references, so we can hyperlink it
        "region_id": "regions", "parent_id": "regions", "homeland_id": "regions",
        "species_id": "species", "faction_id": "factions",
        "location_id": "locations", "headquarters": "locations",
        "owner_id": "characters", "parent_id": None,  # resolved per-table below
    }
    # parent_id points back at the same table the row lives in
    if "parent_id" in row.keys():
        fk_targets["parent_id"] = table
    fields = []
    for key in row.keys():
        if key in SKIP_FIELDS or row[key] in (None, ""):
            continue
        if key in fk_targets:
            tgt = fk_targets[key]
            nm = world.name_of(tgt, row[key])
            val = f'<a href="/entity?type={tgt}&id={row[key]}">{esc(nm)}</a>'
        else:
            val = esc(row[key])
        label = key[:-3] if key.endswith("_id") else key
        fields.append(f"<dt>{esc(label.replace('_',' '))}</dt><dd>{val}</dd>")

    # relationships graph
    rels = world.relationships(table, rid)
    rel_html = ""
    if rels:
        items = []
        for direction, relation, other_t, other_id, notes in rels:
            nm = world.name_of(other_t, other_id)
            link = (f'<a href="/entity?type={other_t}&id={other_id}">{esc(nm)}</a>'
                    if other_t in CATEGORIES else esc(nm))
            verb = esc(relation) if direction == "out" else f"⟵ {esc(relation)}"
            note = f' <span class="tag">{esc(notes)}</span>' if notes else ""
            items.append(f"<li>{verb} — {link}{note}</li>")
        rel_html = f'<div class="rel"><h4>Connections</h4><ul>{"".join(items)}</ul></div>'

    subtitle = f'<div class="subtitle">{esc(row["title"])}</div>' if ("title" in row.keys() and row["title"]) else ""
    desc = f'<div class="desc">{esc(row["description"])}</div>' if ("description" in row.keys() and row["description"]) else ""
    summary = f'<p>{esc(row["summary"])}</p>' if ("summary" in row.keys() and row["summary"]) else ""
    body = (f'<div class="crumb"><a href="/list?type={table}">{meta["icon"]} {esc(meta["label"])}</a> / {esc(row["name"])}</div>'
            f'<div class="detail">'
            f'<h1 class="title">{esc(row["name"])}</h1>{subtitle}{summary}'
            + (f'<dl class="fields">{"".join(fields)}</dl>' if fields else "")
            + desc + rel_html + '</div>')
    return render(world, row["name"], body)


def page_search(world, q):
    q = (q or "").strip()
    if not q:
        return render(world, "Search", '<div class="empty">Type something to search.</div>', q)
    results = world.search(q)
    if not results:
        return render(world, "Search", f'<div class="empty">No matches for “{esc(q)}”.</div>', q)
    cards = []
    for t, r in results:
        m = CATEGORIES[t]
        cards.append(
            f'<a class="card" href="/entity?type={t}&id={r["id"]}">'
            f'<div class="meta">{m["icon"]} {esc(m["label"])}</div>'
            f'<h3>{esc(r["name"])}</h3>'
            + (f'<div class="sum">{esc(r["summary"])}</div>' if r["summary"] else "")
            + '</a>')
    body = (f'<h2>Search · “{esc(q)}” <span class="tag">({len(results)})</span></h2>'
            f'<div class="grid">{"".join(cards)}</div>')
    return render(world, "Search", body, q)


class Handler(BaseHTTPRequestHandler):
    world = None  # set in main()

    def _send(self, body, code=200):
        data = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _send_static(self, path):
        """Serve a file from the static/ directory (no path traversal)."""
        static_dir = os.path.join(ROOT, "static")
        safe = os.path.normpath(os.path.join(static_dir, path.lstrip("/")))
        if not safe.startswith(static_dir) or not os.path.isfile(safe):
            self._send('<div class="empty">Not found.</div>', 404)
            return
        ctype = mimetypes.guess_type(safe)[0] or "application/octet-stream"
        with open(safe, "rb") as fh:
            data = fh.read()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "max-age=86400")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        qs = urllib.parse.parse_qs(parsed.query)
        try:
            if path == "/":
                self._send(page_home(self.world))
            elif path == "/map":
                self._send(page_map(self.world))
            elif path.startswith("/static/"):
                self._send_static(path[len("/static/"):])
            elif path == "/list":
                self._send(page_list(self.world, qs.get("type", [""])[0]))
            elif path == "/entity":
                t = qs.get("type", [""])[0]
                rid = qs.get("id", ["0"])[0]
                self._send(page_entity(self.world, t, rid))
            elif path == "/search":
                self._send(page_search(self.world, qs.get("q", [""])[0]))
            elif path == "/favicon.ico":
                self._send("", 204)
            else:
                self._send('<div class="empty">Not found.</div>', 404)
        except Exception as e:  # keep the server alive, show the error
            self._send(f'<div class="empty">Error: {esc(e)}</div>', 500)

    def log_message(self, *a):  # quieter console
        pass


def main():
    ap = argparse.ArgumentParser(description="Elysium world-database web viewer.")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--db", default=DB_PATH)
    ap.add_argument("--host", default="127.0.0.1")
    args = ap.parse_args()

    if not os.path.exists(args.db):
        print(f"Database not found: {args.db}\nRun:  python3 build_db.py")
        raise SystemExit(1)

    Handler.world = World(args.db)
    server = ThreadingHTTPServer((args.host, args.port), Handler)
    print(f"⚜ Elysium codex serving at http://{args.host}:{args.port}  (Ctrl+C to stop)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nstopped.")


if __name__ == "__main__":
    main()
