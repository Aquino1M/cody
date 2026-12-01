#!/usr/bin/env python3
"""Lightweight multi-threaded HTTP static server + P2P Skin Marketplace & Auth API for COD Zombies Godot Web/Desktop."""
import base64
import hashlib
import hmac
import http.server
import json
import os
import secrets
import socket
import socketserver
import sqlite3
import struct
import sys
import threading
import time
import urllib.parse

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(BASE_DIR)
WEB_DIR = os.path.join(PROJECT_DIR, "web")
SQLITE_PATH = os.environ.get("VOXEL_DB_PATH") or os.path.join(BASE_DIR, "market_db.sqlite")
SECRET_PATH = os.path.join(BASE_DIR, ".hmac_secret")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8060
WS_PORT = PORT + 1

DB_LOCK = threading.Lock()
ROOMS_LOCK = threading.Lock()
ROOMS: dict = {}
WS_ROOMS: dict = {}  # room_id -> list of (conn, send_lock, username)
LOGIN_FAILS: dict = {}  # key -> list of fail timestamps
ALLOWED_WS_OPS = {"player_state", "shoot", "world_state", "buy_door", "hit_zombie", "start_match", "revive"}


def _load_or_create_hmac_key() -> bytes:
    env_key = os.environ.get("VOXEL_SERVER_HMAC_KEY", "").strip()
    if env_key:
        return env_key.encode("utf-8")
    try:
        if os.path.exists(SECRET_PATH):
            with open(SECRET_PATH, "r", encoding="utf-8") as f:
                raw = f.read().strip()
            if len(raw) >= 32:
                return raw.encode("utf-8")
    except Exception:
        pass
    fresh = secrets.token_hex(32)
    try:
        tmp = SECRET_PATH + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(fresh)
        os.replace(tmp, SECRET_PATH)
    except Exception:
        pass
    return fresh.encode("utf-8")


SERVER_HMAC_KEY = _load_or_create_hmac_key()


def _client_run_hash(d: dict) -> str:
    canonical = "%s|%d|%s|%d|%s|%s|%d|%d|%d|%d|%d" % (
        str(d.get("sdk_version", "1.0.0")),
        int(d.get("api_level", 1)),
        str(d.get("map_id", "")),
        int(d.get("seed", 0)),
        str(d.get("mutator_id", "standard")),
        str(d.get("player", "")),
        int(d.get("duration_ms", 0)),
        int(d.get("round_reached", 1)),
        int(d.get("kills", 0)),
        int(d.get("headshots", 0)),
        int(d.get("points", 0)),
    )
    return hashlib.sha256(("vz_champ_sdk_v1|" + canonical).encode("utf-8")).hexdigest()


def _sign_server_run_hmac(d: dict, client_hash: str, verified_player: str) -> str:
    msg = "%s|%d|%s" % (client_hash, int(d.get("started_unix", 0)), verified_player)
    return hmac.new(SERVER_HMAC_KEY, msg.encode("utf-8"), hashlib.sha256).hexdigest()


def _validate_run_plausibility(d: dict) -> tuple[bool, str]:
    map_id = str(d.get("map_id", ""))
    if not (2 <= len(map_id) <= 36) or not all(ch.isalnum() or ch == "_" for ch in map_id):
        return False, "Mapa inválido no relatório."
    rnd = int(d.get("round_reached", 0))
    kills = int(d.get("kills", -1))
    hs = int(d.get("headshots", -1))
    pts = int(d.get("points", -1))
    dur = int(d.get("duration_ms", -1))
    if not (1 <= rnd <= 255):
        return False, "Round fora do intervalo permitido (1-255)."
    if not (0 <= kills <= 100_000) or not (0 <= hs <= kills):
        return False, "Contagem de abates/headshots inconsistente."
    if not (0 <= pts <= 50_000_000) or not (0 <= dur <= 86_400_000):
        return False, "Pontuação ou duração fora dos limites."
    if rnd > 3 and dur < rnd * 2500:
        return False, "Duração incompatível com o round atingido."
    if kills > max(45, int(dur / 150)):
        return False, "Taxa de abates incompatível com a duração da partida."
    if pts > kills * 650 + rnd * 15_000 + 25_000:
        return False, "Pontuação incompatível com os abates registrados."
    got_hash = str(d.get("run_hash", ""))
    if len(got_hash) != 64 or not hmac.compare_digest(got_hash, _client_run_hash(d)):
        return False, "Assinatura run_hash do cliente inválida."
    return True, "ok"


def _hash_pw(pw: str) -> str:
    salt = secrets.token_hex(8)
    dk = hashlib.pbkdf2_hmac("sha256", pw.encode("utf-8"), salt.encode("utf-8"), 120_000).hex()
    return f"pbkdf2${salt}${dk}"


def _verify_pw(pw: str, stored: str) -> bool:
    if stored.startswith("pbkdf2$"):
        parts = stored.split("$")
        if len(parts) != 3:
            return False
        salt, expected = parts[1], parts[2]
        dk = hashlib.pbkdf2_hmac("sha256", pw.encode("utf-8"), salt.encode("utf-8"), 120_000).hex()
        return hmac.compare_digest(dk, expected)
    legacy = hashlib.sha256(("vz935:" + pw).encode("utf-8")).hexdigest()
    return hmac.compare_digest(legacy, stored)


def _cs2_wear_from_float(fval: float) -> tuple[str, str]:
    if fval < 0.07:
        return ("Nova de Fábrica", "FN")
    if fval < 0.15:
        return ("Pouco Usada", "MW")
    if fval < 0.38:
        return ("Testada em Campo", "FT")
    if fval < 0.45:
        return ("Bem Desgastada", "WW")
    return ("Veterana de Guerra", "BS")


def _normalize_db_wear(db: dict) -> bool:
    changed = False
    for lst in db.get("listings", []):
        if isinstance(lst, dict) and "float_val" in lst:
            qname, qcode = _cs2_wear_from_float(float(lst.get("float_val", 0.25)))
            if lst.get("quality") != qname or lst.get("qcode") != qcode:
                lst["quality"] = qname
                lst["qcode"] = qcode
                changed = True
    return changed


def _default_db() -> dict:
    seed_sellers = [
        ("polaceek", "Polaceek"),
        ("dargjf08", "Dargjf08"),
        ("zrubyxx", "ZrubyXx"),
        ("misteriyad", "Misteriyad_Real"),
        ("spursfan0", "Spursfanforever0"),
    ]
    users = {}
    for uname, dname in seed_sellers:
        users[uname] = {
            "username": uname,
            "display_name": dname,
            "pw_hash": _hash_pw("seed_account_locked"),
            "coins": 1200,
            "sales_count": 3,
            "sales_volume": 1250,
            "purchases_count": 2,
            "purchases_volume": 410,
            "pending_items": [],
        }

    listings = [
        {"id": "lst_1", "skin_id": "angel", "weapon_id": "awp", "serial": 730, "float_val": 0.063292, "quality": "Nova de Fábrica", "qcode": "FN", "price": 620, "seller": "misteriyad", "seller_display": "Misteriyad_Real", "created_at": int(time.time()) - 3600},
        {"id": "lst_2", "skin_id": "magma", "weapon_id": "tacticalShotgun", "serial": 913, "float_val": 0.039217, "quality": "Nova de Fábrica", "qcode": "FN", "price": 540, "seller": "zrubyxx", "seller_display": "ZrubyXx", "created_at": int(time.time()) - 3100},
        {"id": "lst_3", "skin_id": "black_hole", "weapon_id": "energy", "serial": 112, "float_val": 0.048110, "quality": "Nova de Fábrica", "qcode": "FN", "price": 1250, "seller": "spursfan0", "seller_display": "Spursfanforever0", "created_at": int(time.time()) - 2800},
        {"id": "lst_4", "skin_id": "butterfly", "weapon_id": "aug", "serial": 744, "float_val": 0.240264, "quality": "Testada em Campo", "qcode": "FT", "price": 260, "seller": "polaceek", "seller_display": "Polaceek", "created_at": int(time.time()) - 2400},
        {"id": "lst_5", "skin_id": "ocean", "weapon_id": "autoShotgun", "serial": 2041, "float_val": 0.134777, "quality": "Pouco Usada", "qcode": "MW", "price": 165, "seller": "dargjf08", "seller_display": "Dargjf08", "created_at": int(time.time()) - 1900},
        {"id": "lst_6", "skin_id": "nightmare_candy", "weapon_id": "tacticalShotgun", "serial": 2871, "float_val": 0.181204, "quality": "Testada em Campo", "qcode": "FT", "price": 290, "seller": "spursfan0", "seller_display": "Spursfanforever0", "created_at": int(time.time()) - 1500},
        {"id": "lst_7", "skin_id": "inferno", "weapon_id": "ak47", "serial": 3250, "float_val": 0.312500, "quality": "Testada em Campo", "qcode": "FT", "price": 135, "seller": "polaceek", "seller_display": "Polaceek", "created_at": int(time.time()) - 900},
        {"id": "lst_8", "skin_id": "gold", "weapon_id": "revolver", "serial": 418, "float_val": 0.052140, "quality": "Nova de Fábrica", "qcode": "FN", "price": 780, "seller": "misteriyad", "seller_display": "Misteriyad_Real", "created_at": int(time.time()) - 600},
        {"id": "lst_9", "skin_id": "emerald_graffiti", "weapon_id": "lmg", "serial": 509, "float_val": 0.094200, "quality": "Pouco Usada", "qcode": "MW", "price": 690, "seller": "zrubyxx", "seller_display": "ZrubyXx", "created_at": int(time.time()) - 300},
    ]
    return {
        "next_listing_id": 100,
        "next_serial": 4000,
        "users": users,
        "sessions": {},
        "listings": listings,
        "transactions": [],
    }


def _get_sqlite_conn() -> sqlite3.Connection:
    conn = sqlite3.connect(SQLITE_PATH, timeout=15.0, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA synchronous=NORMAL")
    conn.executescript(
        """
        CREATE TABLE IF NOT EXISTS meta (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS users (
            username TEXT PRIMARY KEY,
            display_name TEXT NOT NULL,
            pw_hash TEXT NOT NULL,
            coins INTEGER NOT NULL DEFAULT 0,
            sales_count INTEGER NOT NULL DEFAULT 0,
            sales_volume INTEGER NOT NULL DEFAULT 0,
            purchases_count INTEGER NOT NULL DEFAULT 0,
            purchases_volume INTEGER NOT NULL DEFAULT 0,
            pending_items_json TEXT NOT NULL DEFAULT '[]'
        );
        CREATE TABLE IF NOT EXISTS sessions (
            token TEXT PRIMARY KEY,
            username TEXT NOT NULL,
            created_at INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS listings (
            id TEXT PRIMARY KEY,
            item_uid TEXT NOT NULL DEFAULT '',
            skin_id TEXT NOT NULL,
            weapon_id TEXT NOT NULL,
            serial INTEGER NOT NULL,
            float_val REAL NOT NULL,
            quality TEXT NOT NULL,
            qcode TEXT NOT NULL,
            price INTEGER NOT NULL,
            seller TEXT NOT NULL,
            seller_display TEXT NOT NULL,
            created_at INTEGER NOT NULL
        );
        CREATE TABLE IF NOT EXISTS transactions (
            seq INTEGER PRIMARY KEY AUTOINCREMENT,
            id TEXT NOT NULL,
            skin_id TEXT NOT NULL,
            weapon_id TEXT NOT NULL,
            serial INTEGER NOT NULL,
            float_val REAL NOT NULL,
            quality TEXT NOT NULL,
            qcode TEXT NOT NULL,
            price INTEGER NOT NULL,
            fee INTEGER NOT NULL,
            seller_net INTEGER NOT NULL,
            seller TEXT NOT NULL,
            buyer TEXT NOT NULL,
            date TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS championship_runs (
            run_id TEXT PRIMARY KEY,
            player TEXT NOT NULL,
            map_id TEXT NOT NULL,
            mutator_id TEXT NOT NULL,
            seed INTEGER NOT NULL,
            round_reached INTEGER NOT NULL,
            kills INTEGER NOT NULL,
            headshots INTEGER NOT NULL,
            total_damage INTEGER NOT NULL,
            points INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL,
            avg_fps INTEGER NOT NULL,
            run_hash TEXT NOT NULL,
            server_hmac TEXT NOT NULL,
            created_at INTEGER NOT NULL
        );
        """
    )
    return conn


def load_db() -> dict:
    with _get_sqlite_conn() as conn:
        user_count = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]
        if user_count == 0:
            db = _default_db()
            _write_db_tx(conn, db)
            return db
        meta = {r["k"]: r["v"] for r in conn.execute("SELECT k, v FROM meta").fetchall()}
        users = {}
        for r in conn.execute("SELECT * FROM users").fetchall():
            users[r["username"]] = {
                "username": r["username"],
                "display_name": r["display_name"],
                "pw_hash": r["pw_hash"],
                "coins": int(r["coins"]),
                "sales_count": int(r["sales_count"]),
                "sales_volume": int(r["sales_volume"]),
                "purchases_count": int(r["purchases_count"]),
                "purchases_volume": int(r["purchases_volume"]),
                "pending_items": json.loads(r["pending_items_json"] or "[]"),
            }
        sessions = {r["token"]: r["username"] for r in conn.execute("SELECT token, username FROM sessions").fetchall()}
        listings = []
        for r in conn.execute("SELECT * FROM listings ORDER BY created_at DESC, rowid ASC").fetchall():
            listings.append({
                "id": r["id"],
                "item_uid": r["item_uid"],
                "skin_id": r["skin_id"],
                "weapon_id": r["weapon_id"],
                "serial": int(r["serial"]),
                "float_val": float(r["float_val"]),
                "quality": r["quality"],
                "qcode": r["qcode"],
                "price": int(r["price"]),
                "seller": r["seller"],
                "seller_display": r["seller_display"],
                "created_at": int(r["created_at"]),
            })
        transactions = []
        for r in conn.execute("SELECT * FROM transactions ORDER BY seq ASC").fetchall():
            transactions.append({
                "id": r["id"],
                "skin_id": r["skin_id"],
                "weapon_id": r["weapon_id"],
                "serial": int(r["serial"]),
                "float_val": float(r["float_val"]),
                "quality": r["quality"],
                "qcode": r["qcode"],
                "price": int(r["price"]),
                "fee": int(r["fee"]),
                "seller_net": int(r["seller_net"]),
                "seller": r["seller"],
                "buyer": r["buyer"],
                "date": r["date"],
            })
        db = {
            "next_listing_id": int(meta.get("next_listing_id", 100)),
            "next_serial": int(meta.get("next_serial", 4000)),
            "users": users,
            "sessions": sessions,
            "listings": listings,
            "transactions": transactions,
        }
        if _normalize_db_wear(db):
            _write_db_tx(conn, db)
        return db


def _write_db_tx(conn: sqlite3.Connection, db: dict) -> None:
    now_i = int(time.time())
    conn.execute("INSERT OR REPLACE INTO meta (k, v) VALUES (?, ?)", ("next_listing_id", str(int(db.get("next_listing_id", 100)))))
    conn.execute("INSERT OR REPLACE INTO meta (k, v) VALUES (?, ?)", ("next_serial", str(int(db.get("next_serial", 4000)))))
    conn.execute("INSERT OR REPLACE INTO meta (k, v) VALUES (?, ?)", ("schema_version", "2"))

    conn.execute("DELETE FROM users")
    conn.executemany(
        """INSERT INTO users (username, display_name, pw_hash, coins, sales_count, sales_volume, purchases_count, purchases_volume, pending_items_json)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        [
            (
                uname,
                str(u.get("display_name", uname)),
                str(u.get("pw_hash", "")),
                int(u.get("coins", 0)),
                int(u.get("sales_count", 0)),
                int(u.get("sales_volume", 0)),
                int(u.get("purchases_count", 0)),
                int(u.get("purchases_volume", 0)),
                json.dumps(u.get("pending_items", []), ensure_ascii=False),
            )
            for uname, u in db.get("users", {}).items()
        ],
    )

    conn.execute("DELETE FROM sessions")
    conn.executemany(
        "INSERT INTO sessions (token, username, created_at) VALUES (?, ?, ?)",
        [(tok, uname, now_i) for tok, uname in db.get("sessions", {}).items()],
    )

    conn.execute("DELETE FROM listings")
    conn.executemany(
        """INSERT INTO listings (id, item_uid, skin_id, weapon_id, serial, float_val, quality, qcode, price, seller, seller_display, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        [
            (
                str(it["id"]),
                str(it.get("item_uid", "")),
                str(it["skin_id"]),
                str(it["weapon_id"]),
                int(it["serial"]),
                float(it["float_val"]),
                str(it["quality"]),
                str(it.get("qcode", "FT")),
                int(it["price"]),
                str(it["seller"]),
                str(it.get("seller_display", it["seller"])),
                int(it.get("created_at", now_i)),
            )
            for it in db.get("listings", [])
        ],
    )

    existing_tx = conn.execute("SELECT COUNT(*) FROM transactions").fetchone()[0]
    txs = db.get("transactions", [])
    if len(txs) < existing_tx:
        conn.execute("DELETE FROM transactions")
        existing_tx = 0
    new_txs = txs[existing_tx:]
    if new_txs:
        conn.executemany(
            """INSERT INTO transactions (id, skin_id, weapon_id, serial, float_val, quality, qcode, price, fee, seller_net, seller, buyer, date)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            [
                (
                    str(tx["id"]),
                    str(tx["skin_id"]),
                    str(tx["weapon_id"]),
                    int(tx["serial"]),
                    float(tx["float_val"]),
                    str(tx["quality"]),
                    str(tx.get("qcode", "FT")),
                    int(tx["price"]),
                    int(tx["fee"]),
                    int(tx["seller_net"]),
                    str(tx["seller"]),
                    str(tx["buyer"]),
                    str(tx["date"]),
                )
                for tx in new_txs
            ],
        )


def save_db(db: dict) -> None:
    with _get_sqlite_conn() as conn:
        _write_db_tx(conn, db)


def _public_user(u: dict) -> dict:
    return {
        "username": u["username"],
        "display_name": u["display_name"],
        "coins": int(u.get("coins", 0)),
        "sales_count": int(u.get("sales_count", 0)),
        "sales_volume": int(u.get("sales_volume", 0)),
        "purchases_count": int(u.get("purchases_count", 0)),
        "purchases_volume": int(u.get("purchases_volume", 0)),
        "pending_items": list(u.get("pending_items", [])),
    }


class MarketHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "application/javascript",
        ".mjs": "application/javascript",
        ".json": "application/json",
    }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)

    def log_message(self, format, *args):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        self.send_header("Pragma", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        origin = self.headers.get("Origin", "")
        if origin.startswith("http://127.0.0.1") or origin.startswith("http://localhost"):
            self.send_header("Access-Control-Allow-Origin", origin)
        else:
            self.send_header("Access-Control-Allow-Origin", f"http://127.0.0.1:{PORT}")
        self.send_header("Vary", "Origin")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        super().end_headers()

    def _send_json(self, code: int, payload: dict) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _read_json(self) -> dict:
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 2_000_000:
                return {}
            body = self.rfile.read(length).decode("utf-8")
            val = json.loads(body)
            return val if isinstance(val, dict) else {}
        except Exception:
            return {}

    def _auth_user(self, db: dict) -> str:
        auth = self.headers.get("Authorization", "")
        if auth.startswith("Bearer "):
            tok = auth[7:].strip()
            return str(db.get("sessions", {}).get(tok, ""))
        return ""

    def do_OPTIONS(self):
        self.send_response(204)
        self.end_headers()

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        if not path.startswith("/api/"):
            return super().do_GET()

        with DB_LOCK:
            db = load_db()
            if path == "/api/ping":
                with _get_sqlite_conn() as conn:
                    runs_count = conn.execute("SELECT COUNT(*) FROM championship_runs").fetchone()[0]
                return self._send_json(200, {
                    "ok": True,
                    "storage": "sqlite3",
                    "hmac_enabled": True,
                    "users_count": len(db["users"]),
                    "listings_count": len(db["listings"]),
                    "verified_runs_count": runs_count,
                })

            if path == "/api/sdk/leaderboard":
                qs = urllib.parse.parse_qs(parsed.query)
                map_filter = (qs.get("map_id", [""])[0] or "").strip()
                with _get_sqlite_conn() as conn:
                    if map_filter:
                        rows = conn.execute(
                            """SELECT run_id, player, map_id, mutator_id, round_reached, kills, headshots, points, duration_ms, created_at, server_hmac
                               FROM championship_runs WHERE map_id = ?
                               ORDER BY round_reached DESC, points DESC, kills DESC LIMIT 25""",
                            (map_filter,),
                        ).fetchall()
                    else:
                        rows = conn.execute(
                            """SELECT run_id, player, map_id, mutator_id, round_reached, kills, headshots, points, duration_ms, created_at, server_hmac
                               FROM championship_runs
                               ORDER BY round_reached DESC, points DESC, kills DESC LIMIT 25"""
                        ).fetchall()
                entries = [
                    {
                        "run_id": r["run_id"],
                        "player": r["player"],
                        "map_id": r["map_id"],
                        "mutator_id": r["mutator_id"],
                        "round_reached": int(r["round_reached"]),
                        "kills": int(r["kills"]),
                        "headshots": int(r["headshots"]),
                        "points": int(r["points"]),
                        "duration_ms": int(r["duration_ms"]),
                        "created_at": int(r["created_at"]),
                        "hmac_prefix": str(r["server_hmac"])[:16],
                    }
                    for r in rows
                ]
                return self._send_json(200, {"ok": True, "leaderboard": entries})

            uname = self._auth_user(db)
            if not uname or uname not in db["users"]:
                return self._send_json(401, {"ok": False, "error": "Faça login no servidor para acessar o Mercado."})

            if path == "/api/auth/me":
                u = db["users"][uname]
                pending = list(u.get("pending_items", []))
                if pending:
                    u["pending_items"] = []
                    save_db(db)
                pub = _public_user(u)
                pub["claimed_items"] = pending
                return self._send_json(200, {"ok": True, "user": pub})

            if path == "/api/market/listings":
                return self._send_json(200, {
                    "ok": True,
                    "listings": db["listings"],
                    "user": _public_user(db["users"][uname]),
                })

            if path == "/api/profile":
                qs = urllib.parse.parse_qs(parsed.query)
                target = (qs.get("user", [uname])[0] or uname).strip().lower()
                if target not in db["users"]:
                    # Search display_name match
                    matched = ""
                    for uk, uv in db["users"].items():
                        if target in uk.lower() or target in uv["display_name"].lower():
                            matched = uk
                            break
                    if not matched:
                        return self._send_json(404, {"ok": False, "error": "Usuário não encontrado."})
                    target = matched

                txs = [
                    t for t in db["transactions"]
                    if t["seller"] == target or t["buyer"] == target
                ]
                my_listings = [l for l in db["listings"] if l["seller"] == target]
                return self._send_json(200, {
                    "ok": True,
                    "profile": _public_user(db["users"][target]),
                    "transactions": txs[-50:][::-1],
                    "listings": my_listings,
                })

            if path == "/api/rooms/list":
                with ROOMS_LOCK:
                    _prune_stale_rooms()
                    pub_rooms = [_public_room(r) for r in ROOMS.values() if not r.get("is_private", False)]
                    pub_rooms.sort(key=lambda x: x["updated_at"], reverse=True)
                return self._send_json(200, {"ok": True, "rooms": pub_rooms, "ws_port": WS_PORT})

            if path == "/api/rooms/current":
                qs = urllib.parse.parse_qs(parsed.query)
                rid = (qs.get("room_id", [""])[0] or "").strip()
                with ROOMS_LOCK:
                    _prune_stale_rooms()
                    r = ROOMS.get(rid)
                    if not r:
                        return self._send_json(404, {"ok": False, "error": "Sala não encontrada ou encerrada."})
                    now_t = time.time()
                    for p in r.get("players", []):
                        if p["username"] == uname:
                            p["last_seen"] = now_t
                    r["updated_at"] = now_t
                    return self._send_json(200, {"ok": True, "room": _public_room(r), "ws_port": WS_PORT})

        return self._send_json(404, {"ok": False, "error": "Rota não encontrada"})

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        if not path.startswith("/api/"):
            return self._send_json(404, {"ok": False, "error": "Not found"})

        data = self._read_json()
        with DB_LOCK:
            db = load_db()

            if path == "/api/auth/register":
                raw_user = str(data.get("username", "")).strip()
                uname = "".join(ch for ch in raw_user.lower() if ch.isalnum() or ch in ("_", "."))
                pw = str(data.get("password", ""))
                disp = str(data.get("display_name", raw_user)).strip() or uname
                start_coins = max(0, min(500, int(data.get("local_coins", 150))))
                if len(uname) < 3 or len(pw) < 3:
                    return self._send_json(400, {"ok": False, "error": "Usuário e senha precisam de pelo menos 3 caracteres."})
                if uname in db["users"]:
                    return self._send_json(409, {"ok": False, "error": "Usuário já cadastrado. Faça login!"})
                db["users"][uname] = {
                    "username": uname,
                    "display_name": disp,
                    "pw_hash": _hash_pw(pw),
                    "coins": start_coins,
                    "sales_count": 0,
                    "sales_volume": 0,
                    "purchases_count": 0,
                    "purchases_volume": 0,
                    "pending_items": [],
                }
                tok = secrets.token_hex(24)
                db["sessions"][tok] = uname
                save_db(db)
                return self._send_json(200, {"ok": True, "token": tok, "user": _public_user(db["users"][uname])})

            if path == "/api/auth/login":
                uname = "".join(ch for ch in str(data.get("username", "")).strip().lower() if ch.isalnum() or ch in ("_", "."))
                pw = str(data.get("password", ""))
                rl_key = f"{self.client_address[0]}:{uname}"
                now_ts = time.time()
                fails = [t for t in LOGIN_FAILS.get(rl_key, []) if now_ts - t < 60.0]
                LOGIN_FAILS[rl_key] = fails
                if len(fails) >= 8:
                    return self._send_json(429, {"ok": False, "error": "Muitas tentativas de login. Aguarde 1 minuto."})
                if uname not in db["users"]:
                    fails.append(now_ts)
                    LOGIN_FAILS[rl_key] = fails
                    return self._send_json(401, {"ok": False, "error": "Usuário não encontrado. Crie uma conta primeiro."})
                u = db["users"][uname]
                if not _verify_pw(pw, str(u["pw_hash"])):
                    fails.append(now_ts)
                    LOGIN_FAILS[rl_key] = fails
                    return self._send_json(401, {"ok": False, "error": "Senha incorreta."})
                LOGIN_FAILS.pop(rl_key, None)
                tok = secrets.token_hex(24)
                db["sessions"][tok] = uname
                pending = list(u.get("pending_items", []))
                if pending:
                    u["pending_items"] = []
                save_db(db)
                pub = _public_user(u)
                pub["claimed_items"] = pending
                return self._send_json(200, {"ok": True, "token": tok, "user": pub})

            if path == "/api/sdk/submit_run":
                run_obj = data.get("run", data) if isinstance(data.get("run", data), dict) else {}
                ok_p, reason = _validate_run_plausibility(run_obj)
                if not ok_p:
                    return self._send_json(400, {"ok": False, "verified": False, "error": reason})
                auth_u = self._auth_user(db)
                raw_player = auth_u if (auth_u and auth_u in db["users"]) else str(run_obj.get("player", "local_dev"))
                verified_player = "".join(ch for ch in raw_player.lower() if ch.isalnum() or ch in ("_", "."))[:24] or "local_dev"
                client_hash = str(run_obj.get("run_hash", ""))
                server_hmac = _sign_server_run_hmac(run_obj, client_hash, verified_player)
                run_id = "run_" + secrets.token_hex(8)
                now_i = int(time.time())
                with _get_sqlite_conn() as conn:
                    conn.execute(
                        """INSERT INTO championship_runs
                           (run_id, player, map_id, mutator_id, seed, round_reached, kills, headshots, total_damage, points, duration_ms, avg_fps, run_hash, server_hmac, created_at)
                           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                        (
                            run_id,
                            verified_player,
                            str(run_obj.get("map_id", "")),
                            str(run_obj.get("mutator_id", "standard"))[:32],
                            int(run_obj.get("seed", 0)),
                            int(run_obj.get("round_reached", 1)),
                            int(run_obj.get("kills", 0)),
                            int(run_obj.get("headshots", 0)),
                            int(run_obj.get("total_damage", 0)),
                            int(run_obj.get("points", 0)),
                            int(run_obj.get("duration_ms", 0)),
                            int(run_obj.get("avg_fps", 0)),
                            client_hash,
                            server_hmac,
                            now_i,
                        ),
                    )
                return self._send_json(200, {
                    "ok": True,
                    "verified": True,
                    "run_id": run_id,
                    "player": verified_player,
                    "server_hmac": server_hmac,
                    "created_at": now_i,
                })

            if path == "/api/sdk/verify_run":
                run_obj = data.get("run", data) if isinstance(data.get("run", data), dict) else {}
                got_hmac = str(data.get("server_hmac", run_obj.get("server_hmac", ""))).strip()
                verified_player = str(data.get("verified_player", run_obj.get("verified_player", run_obj.get("player", "")))).strip().lower()
                verified_player = "".join(ch for ch in verified_player if ch.isalnum() or ch in ("_", "."))[:24] or "local_dev"
                ok_p, reason = _validate_run_plausibility(run_obj)
                client_hash = str(run_obj.get("run_hash", ""))
                expected_hmac = _sign_server_run_hmac(run_obj, client_hash, verified_player)
                hmac_ok = len(got_hmac) == 64 and hmac.compare_digest(got_hmac, expected_hmac)
                valid = ok_p and hmac_ok
                return self._send_json(200, {
                    "ok": True,
                    "valid": valid,
                    "client_hash_valid": ok_p,
                    "server_hmac_valid": hmac_ok,
                    "reason": "Assinatura HMAC autêntica." if valid else (reason if not ok_p else "Assinatura HMAC do servidor adulterada ou inválida."),
                })

            uname = self._auth_user(db)
            if not uname or uname not in db["users"]:
                return self._send_json(401, {"ok": False, "error": "Sessão inválida ou expirada. Faça login!"})

            if path == "/api/auth/logout":
                auth = self.headers.get("Authorization", "")
                if auth.startswith("Bearer "):
                    db["sessions"].pop(auth[7:].strip(), None)
                    save_db(db)
                return self._send_json(200, {"ok": True})

            if path == "/api/wallet/sync":
                # Keep server coin balance aligned while capping per-sync positive minting
                u = db["users"][uname]
                if "coins" in data:
                    cur_c = max(0, int(u.get("coins", 0)))
                    req_c = max(0, min(50_000_000, int(data["coins"])))
                    if req_c > cur_c + 5000:
                        req_c = cur_c + 5000
                    u["coins"] = req_c
                pending = list(u.get("pending_items", []))
                if pending:
                    u["pending_items"] = []
                save_db(db)
                pub = _public_user(u)
                pub["claimed_items"] = pending
                return self._send_json(200, {"ok": True, "user": pub})

            if path == "/api/market/sell":
                price = int(data.get("price", 0))
                if price < 10 or price > 100_000_000:
                    return self._send_json(400, {"ok": False, "error": "Preço deve ser entre 10 e 100.000.000."})
                skin_id = "".join(ch for ch in str(data.get("skin_id", "desert")) if ch.isalnum() or ch == "_")[:32] or "desert"
                weapon_id = "".join(ch for ch in str(data.get("weapon_id", "rifle")) if ch.isalnum() or ch == "_")[:32] or "rifle"
                float_val = max(0.000001, min(0.999999, float(data.get("float_val", 0.15))))
                qname, qcode = _cs2_wear_from_float(float_val)
                lid = "lst_%d" % db["next_listing_id"]
                db["next_listing_id"] += 1
                serial = int(data.get("serial", 0))
                if serial <= 0:
                    serial = db["next_serial"]
                    db["next_serial"] += 1
                u = db["users"][uname]
                listing = {
                    "id": lid,
                    "item_uid": str(data.get("uid", ""))[:48],
                    "skin_id": skin_id,
                    "weapon_id": weapon_id,
                    "serial": serial,
                    "float_val": round(float_val, 6),
                    "quality": qname,
                    "qcode": qcode,
                    "price": price,
                    "seller": uname,
                    "seller_display": u["display_name"],
                    "created_at": int(time.time()),
                }
                db["listings"].insert(0, listing)
                save_db(db)
                return self._send_json(200, {"ok": True, "listing": listing, "user": _public_user(u)})

            if path == "/api/market/price":
                lid = str(data.get("listing_id", ""))
                new_price = int(data.get("price", 0))
                if new_price < 10 or new_price > 100_000_000:
                    return self._send_json(400, {"ok": False, "error": "Preço deve ser entre 10 e 100.000.000."})
                for it in db["listings"]:
                    if it["id"] == lid and it["seller"] == uname:
                        it["price"] = new_price
                        save_db(db)
                        return self._send_json(200, {"ok": True, "listing": it, "user": _public_user(db["users"][uname])})
                return self._send_json(404, {"ok": False, "error": "Anúncio não encontrado ou sem permissão."})

            if path == "/api/market/buy":
                lid = str(data.get("listing_id", ""))
                idx = -1
                for i, it in enumerate(db["listings"]):
                    if it["id"] == lid:
                        idx = i
                        break
                if idx < 0:
                    return self._send_json(404, {"ok": False, "error": "Este item já foi comprado ou removido."})
                item = db["listings"][idx]
                seller = item["seller"]
                if seller == uname:
                    return self._send_json(400, {"ok": False, "error": "Você não pode comprar seu próprio anúncio (use Cancelar)."})
                buyer_u = db["users"][uname]
                price = int(item["price"])
                if int(buyer_u["coins"]) < price:
                    return self._send_json(400, {"ok": False, "error": "Moedas insuficientes! Precisa de %d." % price})

                fee = int(price * 0.05) if price >= 20 else 0
                seller_net = max(1, price - fee)
                db["listings"].pop(idx)
                buyer_u["coins"] = int(buyer_u["coins"]) - price
                buyer_u["purchases_count"] = int(buyer_u.get("purchases_count", 0)) + 1
                buyer_u["purchases_volume"] = int(buyer_u.get("purchases_volume", 0)) + price

                if seller in db["users"]:
                    su = db["users"][seller]
                    su["coins"] = int(su.get("coins", 0)) + seller_net
                    su["sales_count"] = int(su.get("sales_count", 0)) + 1
                    su["sales_volume"] = int(su.get("sales_volume", 0)) + seller_net

                tx = {
                    "id": "tx_%d" % (len(db["transactions"]) + 1),
                    "skin_id": item["skin_id"],
                    "weapon_id": item["weapon_id"],
                    "serial": item["serial"],
                    "float_val": item["float_val"],
                    "quality": item["quality"],
                    "qcode": str(item.get("qcode", "FT")),
                    "price": price,
                    "fee": fee,
                    "seller_net": seller_net,
                    "seller": seller,
                    "buyer": uname,
                    "date": time.strftime("%d/%m %H:%M"),
                }
                db["transactions"].append(tx)
                save_db(db)
                return self._send_json(200, {"ok": True, "bought": item, "tx": tx, "user": _public_user(buyer_u)})

            if path == "/api/market/cancel":
                lid = str(data.get("listing_id", ""))
                for i, it in enumerate(db["listings"]):
                    if it["id"] == lid and it["seller"] == uname:
                        removed = db["listings"].pop(i)
                        save_db(db)
                        return self._send_json(200, {"ok": True, "returned": removed, "user": _public_user(db["users"][uname])})
                return self._send_json(404, {"ok": False, "error": "Anúncio não encontrado."})

            if path == "/api/rooms/create":
                u = db["users"][uname]
                rname = str(data.get("name", "")).strip()[:36] or ("ESQUADRÃO DE @" + u["display_name"])
                map_id = str(data.get("map_id", "hospital")).strip()
                if map_id not in ("hospital", "escola", "tacos", "metro"):
                    map_id = "hospital"
                is_priv = bool(data.get("is_private", False))
                max_p = max(2, min(4, int(data.get("max_players", 4))))
                lvl = max(1, int(data.get("level", 1)))
                now_t = time.time()
                with ROOMS_LOCK:
                    _prune_stale_rooms()
                    _remove_user_from_rooms(uname)
                    code = _gen_room_code()
                    rid = "room_" + secrets.token_hex(4)
                    room = {
                        "id": rid,
                        "code": code,
                        "name": rname,
                        "map_id": map_id,
                        "is_private": is_priv,
                        "max_players": max_p,
                        "host": uname,
                        "host_display": u["display_name"],
                        "players": [{"username": uname, "display_name": u["display_name"], "level": lvl, "ready": True, "last_seen": now_t}],
                        "status": "waiting",
                        "updated_at": now_t,
                    }
                    ROOMS[rid] = room
                return self._send_json(200, {"ok": True, "room": _public_room(room), "ws_port": WS_PORT})

            if path == "/api/rooms/join":
                u = db["users"][uname]
                rid = str(data.get("room_id", "")).strip()
                code = str(data.get("code", "")).strip().upper().replace(" ", "")
                lvl = max(1, int(data.get("level", 1)))
                now_t = time.time()
                with ROOMS_LOCK:
                    _prune_stale_rooms()
                    target = ROOMS.get(rid) if rid else None
                    if not target and code:
                        for r in ROOMS.values():
                            if r["code"].upper() == code:
                                target = r
                                break
                    if not target:
                        return self._send_json(404, {"ok": False, "error": "SALA NÃO ENCONTRADA"})
                    already = any(p["username"] == uname for p in target["players"])
                    if not already and target.get("status", "waiting") == "playing":
                        return self._send_json(409, {"ok": False, "error": "PARTIDA JÁ INICIADA"})
                    if not already and len(target["players"]) >= target["max_players"]:
                        return self._send_json(400, {"ok": False, "error": "SALA CHEIA (%d/%d)" % (len(target["players"]), target["max_players"])})
                    if not already:
                        _remove_user_from_rooms(uname)
                        target["players"].append({"username": uname, "display_name": u["display_name"], "level": lvl, "ready": False, "last_seen": now_t})
                    else:
                        for p in target["players"]:
                            if p["username"] == uname:
                                p["last_seen"] = now_t
                                p["level"] = lvl
                    target["updated_at"] = now_t
                    return self._send_json(200, {"ok": True, "room": _public_room(target), "ws_port": WS_PORT})

            if path == "/api/rooms/ready":
                rid = str(data.get("room_id", "")).strip()
                ready_val = bool(data.get("ready", True))
                now_t = time.time()
                with ROOMS_LOCK:
                    r = ROOMS.get(rid)
                    if not r:
                        return self._send_json(404, {"ok": False, "error": "Sala não encontrada."})
                    found = False
                    for p in r["players"]:
                        if p["username"] == uname:
                            p["ready"] = ready_val
                            p["last_seen"] = now_t
                            found = True
                            break
                    if not found:
                        return self._send_json(403, {"ok": False, "error": "Você não está nesta sala."})
                    r["updated_at"] = now_t
                    return self._send_json(200, {"ok": True, "room": _public_room(r), "ws_port": WS_PORT})

            if path == "/api/rooms/update":
                rid = str(data.get("room_id", "")).strip()
                now_t = time.time()
                with ROOMS_LOCK:
                    r = ROOMS.get(rid)
                    if not r:
                        return self._send_json(404, {"ok": False, "error": "Sala não encontrada."})
                    if r["host"] != uname:
                        return self._send_json(403, {"ok": False, "error": "Apenas o Host pode alterar a operação."})
                    if "map_id" in data:
                        mid = str(data["map_id"]).strip()
                        if mid in ("hospital", "escola", "tacos", "metro"):
                            r["map_id"] = mid
                    if "is_private" in data:
                        r["is_private"] = bool(data["is_private"])
                    for p in r["players"]:
                        if p["username"] == uname:
                            p["last_seen"] = now_t
                    r["updated_at"] = now_t
                    return self._send_json(200, {"ok": True, "room": _public_room(r), "ws_port": WS_PORT})

            if path == "/api/rooms/leave":
                with ROOMS_LOCK:
                    _remove_user_from_rooms(uname)
                return self._send_json(200, {"ok": True})

            if path == "/api/rooms/start":
                rid = str(data.get("room_id", "")).strip()
                with ROOMS_LOCK:
                    r = ROOMS.get(rid)
                    if not r:
                        return self._send_json(404, {"ok": False, "error": "Sala não encontrada."})
                    if r["host"] != uname:
                        return self._send_json(403, {"ok": False, "error": "Apenas o anfitrião pode iniciar a partida."})
                    r["status"] = "playing"
                    r["updated_at"] = time.time()
                    return self._send_json(200, {"ok": True, "room": _public_room(r), "ws_port": WS_PORT})

        return self._send_json(404, {"ok": False, "error": "Rota não encontrada"})


def _gen_room_code() -> str:
    alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    for _ in range(30):
        c = "".join(secrets.choice(alphabet) for _ in range(6))
        if not any(r["code"] == c for r in ROOMS.values()):
            return c
    return secrets.token_hex(3).upper()


def _prune_stale_rooms() -> None:
    now = time.time()
    dead_ids = []
    for rid, r in ROOMS.items():
        if r.get("status", "waiting") == "waiting":
            # Prune silent disconnected lobby peers after 25s (clients poll every 2s)
            kept = []
            for p in r.get("players", []):
                last_s = float(p.get("last_seen", r.get("updated_at", now)))
                if now - last_s <= 25.0:
                    kept.append(p)
            r["players"] = kept
        ttl = 900.0 if r.get("status", "waiting") == "playing" else 45.0
        if len(r.get("players", [])) == 0 or (now - float(r.get("updated_at", now)) > ttl):
            dead_ids.append(rid)
        elif not any(p["username"] == r["host"] for p in r["players"]):
            r["host"] = r["players"][0]["username"]
            r["host_display"] = r["players"][0]["display_name"]
            r["players"][0]["ready"] = True
    for rid in dead_ids:
        ROOMS.pop(rid, None)


def _public_room(r: dict) -> dict:
    clean_players = []
    for p in r.get("players", []):
        clean_players.append({
            "username": p["username"],
            "display_name": p["display_name"],
            "level": int(p.get("level", 1)),
            "ready": bool(p.get("ready", p["username"] == r["host"])),
        })
    return {
        "id": r["id"],
        "code": r["code"],
        "name": r["name"],
        "map_id": r["map_id"],
        "is_private": r["is_private"],
        "max_players": r["max_players"],
        "host": r["host"],
        "host_display": r["host_display"],
        "players": clean_players,
        "status": r["status"],
        "updated_at": r["updated_at"],
    }


def _remove_user_from_rooms(uname: str) -> None:
    empty_ids = []
    for rid, r in ROOMS.items():
        before = len(r["players"])
        r["players"] = [p for p in r["players"] if p["username"] != uname]
        if len(r["players"]) != before:
            r["updated_at"] = time.time()
            if len(r["players"]) == 0:
                empty_ids.append(rid)
            elif r["host"] == uname:
                r["host"] = r["players"][0]["username"]
                r["host_display"] = r["players"][0]["display_name"]
                r["players"][0]["ready"] = True
    for rid in empty_ids:
        ROOMS.pop(rid, None)


def _ws_send_frame(conn: socket.socket, lock: threading.Lock, text: str) -> bool:
    raw = text.encode("utf-8")
    n = len(raw)
    if n < 126:
        hdr = bytes([0x81, n])
    elif n < 65536:
        hdr = struct.pack("!BBH", 0x81, 126, n)
    else:
        hdr = struct.pack("!BBQ", 0x81, 127, n)
    try:
        with lock:
            conn.sendall(hdr + raw)
        return True
    except Exception:
        return False


def _ws_recv_exact(conn: socket.socket, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        chunk = conn.recv(n - len(buf))
        if not chunk:
            return b""
        buf.extend(chunk)
    return bytes(buf)


def _ws_handle_client(conn: socket.socket) -> None:
    room_id = ""
    user = ""
    ws_times: list = []
    send_lock = threading.Lock()
    try:
        req = b""
        while b"\r\n\r\n" not in req and len(req) < 8192:
            chunk = conn.recv(1024)
            if not chunk:
                return
            req += chunk
        hdr_text = req.decode("utf-8", errors="ignore")
        ws_key = ""
        for line in hdr_text.split("\r\n"):
            if line.lower().startswith("sec-websocket-key:"):
                ws_key = line.split(":", 1)[1].strip()
                break
        if not ws_key:
            return
        accept = base64.b64encode(
            hashlib.sha1((ws_key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("utf-8")).digest()
        ).decode("ascii")
        resp = (
            "HTTP/1.1 101 Switching Protocols\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        ).encode("ascii")
        conn.sendall(resp)

        while True:
            b12 = _ws_recv_exact(conn, 2)
            if not b12:
                break
            opcode = b12[0] & 0x0F
            masked = (b12[1] & 0x80) != 0
            plen = b12[1] & 0x7F
            if plen == 126:
                ext = _ws_recv_exact(conn, 2)
                if not ext:
                    break
                plen = struct.unpack("!H", ext)[0]
            elif plen == 127:
                ext = _ws_recv_exact(conn, 8)
                if not ext:
                    break
                plen = struct.unpack("!Q", ext)[0]
            if plen > 65536:
                break
            mask = _ws_recv_exact(conn, 4) if masked else b""
            payload = bytearray(_ws_recv_exact(conn, plen)) if plen > 0 else bytearray()
            if masked and len(mask) == 4:
                for i in range(len(payload)):
                    payload[i] ^= mask[i % 4]
            if opcode == 0x8:
                break
            if opcode == 0x9:
                with send_lock:
                    conn.sendall(bytes([0x8A, 0]))
                continue
            if opcode not in (0x1, 0x2):
                continue
            msg_str = payload.decode("utf-8", errors="ignore")
            try:
                msg = json.loads(msg_str)
            except Exception:
                continue
            op = str(msg.get("op", ""))
            if op == "hello":
                cand_room = str(msg.get("room_id", ""))
                tok = str(msg.get("token", ""))
                with DB_LOCK:
                    db = load_db()
                    auth_u = str(db.get("sessions", {}).get(tok, "")) if tok else ""
                with ROOMS_LOCK:
                    rm = ROOMS.get(cand_room)
                    valid_member = bool(rm and auth_u and any(p["username"] == auth_u for p in rm.get("players", [])))
                    if valid_member:
                        room_id = cand_room
                        user = auth_u
                        WS_ROOMS.setdefault(room_id, []).append((conn, send_lock, user))
                    else:
                        break
                continue
            if room_id:
                if op not in ALLOWED_WS_OPS:
                    continue
                now_ws = time.monotonic()
                ws_times.append(now_ws)
                while ws_times and now_ws - ws_times[0] > 1.0:
                    ws_times.pop(0)
                if len(ws_times) > 65:
                    continue
                msg["user"] = user
                with ROOMS_LOCK:
                    rm = ROOMS.get(room_id)
                    if not rm or (op in ("world_state", "start_match") and rm.get("host") != user):
                        continue
                    peers = list(WS_ROOMS.get(room_id, []))
                clean_str = json.dumps(msg, ensure_ascii=False)
                for p_conn, p_lock, _p_user in peers:
                    if p_conn is not conn:
                        _ws_send_frame(p_conn, p_lock, clean_str)
    except Exception:
        pass
    finally:
        if room_id:
            with ROOMS_LOCK:
                if room_id in WS_ROOMS:
                    WS_ROOMS[room_id] = [item for item in WS_ROOMS[room_id] if item[0] is not conn]
                    if not WS_ROOMS[room_id]:
                        WS_ROOMS.pop(room_id, None)
        try:
            conn.close()
        except Exception:
            pass


def _start_ws_server() -> None:
    ws_sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    ws_sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    ws_sock.bind(("0.0.0.0", WS_PORT))
    ws_sock.listen(64)
    while True:
        try:
            c, _addr = ws_sock.accept()
            threading.Thread(target=_ws_handle_client, args=(c,), daemon=True).start()
        except Exception:
            time.sleep(0.1)


class ThreadingHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


if __name__ == "__main__":
    threading.Thread(target=_start_ws_server, daemon=True).start()
    srv = ThreadingHTTPServer(("0.0.0.0", PORT), MarketHandler)
    print(f"Servidor COD Zombies + Mercado P2P + Salas Co-op ativo em http://127.0.0.1:{PORT}/index.html (WS :{WS_PORT})")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
