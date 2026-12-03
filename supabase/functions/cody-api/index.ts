// CODY ZOMBIES — Supabase Edge Function Backend (Auth, Cloud Save, P2P Market, Leaderboard & Multiplayer Rooms)
// Deploy: npx supabase functions deploy cody-api --no-verify-jwt
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

const FEE_RATE = 0.05;
const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

const USER_PUBLIC_COLS = "username,display_name,coins,sales_count,sales_volume,purchases_count,purchases_volume,best_round";
const LISTING_PUBLIC_COLS = "id,item_uid,seller,seller_display,weapon_id,skin_id,serial,float_val,quality,qcode,price,status,created_at";
const TX_PUBLIC_COLS = "id,listing_id,buyer,seller,weapon_id,skin_id,serial,float_val,price,fee,net,created_at";
const ROOM_PUBLIC_COLS = "id,code,name,map_id,is_private,max_players,host,host_display,players,status,updated_at";
const LB_PUBLIC_COLS = "username,display_name,map_id,round,kills,headshots,score,duration_sec,mutator,verified,created_at";
let lastRoomPruneMs = 0;

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
  });
}

async function sha256Hex(input: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(input));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

function genToken(): string {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  return "cz_" + Array.from(bytes).map((b) => b.toString(16).padStart(2, "0")).join("");
}

function genRoomCode(): string {
  const bytes = new Uint8Array(6);
  crypto.getRandomValues(bytes);
  return Array.from(bytes).map((b) => CODE_ALPHABET[b % CODE_ALPHABET.length]).join("");
}

function publicUser(u: Record<string, unknown>) {
  return {
    username: u.username,
    display_name: u.display_name,
    coins: Number(u.coins ?? 0),
    sales_count: Number(u.sales_count ?? 0),
    sales_volume: Number(u.sales_volume ?? 0),
    purchases_count: Number(u.purchases_count ?? 0),
    purchases_volume: Number(u.purchases_volume ?? 0),
    best_round: Number(u.best_round ?? 0),
  };
}

function wearFromFloat(f: number): [string, string] {
  if (f < 0.07) return ["Nova de Fábrica", "FN"];
  if (f < 0.15) return ["Pouco Usada", "MW"];
  if (f < 0.38) return ["Testada em Campo", "FT"];
  if (f < 0.45) return ["Bem Desgastada", "WW"];
  return ["Veterana de Guerra", "BS"];
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const sb = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });

  const url = new URL(req.url);
  // Strip /functions/v1/cody-api or /cody-api prefix so path starts with /api/...
  const idx = url.pathname.indexOf("/api/");
  const path = idx >= 0 ? url.pathname.slice(idx) : url.pathname;

  let body: Record<string, unknown> = {};
  if (req.method === "POST") {
    try {
      body = await req.json();
    } catch {
      body = {};
    }
  }

  const authHeader = req.headers.get("authorization") ?? "";
  const token = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";

  async function requireUser(includeSave = false): Promise<Record<string, unknown> | null> {
    if (!token) return null;
    const { data: sess } = await sb.from("cz_sessions").select("username").eq("token", token).maybeSingle();
    if (!sess) return null;
    const cols = includeSave ? `${USER_PUBLIC_COLS},save_json` : USER_PUBLIC_COLS;
    const { data: usr } = await sb.from("cz_users").select(cols).eq("username", sess.username).maybeSingle();
    return usr ?? null;
  }

  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";

  // ---------------- Health & Ping ----------------
  if (path === "/api/ping" || path === "/api/health" || path === "/") {
    return json({ ok: true, service: "cody-zombies-supabase", realtime: true, supabase_anon_key: anonKey, time: Date.now() });
  }

  // ---------------- Auth ----------------
  if (path === "/api/auth/register" && req.method === "POST") {
    const rawUser = String(body.username ?? "").trim().toLowerCase();
    const display = String(body.display_name ?? rawUser).trim().slice(0, 24) || rawUser;
    const password = String(body.password ?? "");
    const confirmPassword = body.confirm_password !== undefined ? String(body.confirm_password) : password;
    const startCoins = Math.max(0, Number(body.coins ?? body.local_coins ?? 500));
    if (rawUser.length < 3 || rawUser.length > 20 || !/^[a-z0-9_.-]+$/.test(rawUser)) {
      return json({ ok: false, error: "Nickname deve ter 3-20 caracteres (letras, números, _ . -)." }, 400);
    }
    if (password.length < 4) {
      return json({ ok: false, error: "Senha precisa ter pelo menos 4 caracteres." }, 400);
    }
    if (confirmPassword !== password) {
      return json({ ok: false, error: "As senhas não conferem." }, 400);
    }
    const { data: existing } = await sb.from("cz_users").select("username").eq("username", rawUser).maybeSingle();
    if (existing) return json({ ok: false, error: "Usuário já existe." }, 409);

    const passHash = await sha256Hex(`cody_zombies_salt:${rawUser}:${password}`);
    const { data: created, error } = await sb.from("cz_users").insert({
      username: rawUser,
      display_name: display,
      pass_hash: passHash,
      coins: startCoins,
    }).select("*").single();
    if (error || !created) return json({ ok: false, error: "Erro ao criar conta." }, 500);

    const newTok = genToken();
    await sb.from("cz_sessions").insert({ token: newTok, username: rawUser });
    return json({ ok: true, token: newTok, user: publicUser(created), supabase_anon_key: anonKey });
  }

  if (path === "/api/auth/login" && req.method === "POST") {
    const rawUser = String(body.username ?? "").trim().toLowerCase();
    const password = String(body.password ?? "");
    const { data: usr } = await sb.from("cz_users").select(`${USER_PUBLIC_COLS},pass_hash`).eq("username", rawUser).maybeSingle();
    const passHash = await sha256Hex(`cody_zombies_salt:${rawUser}:${password}`);
    if (!usr || usr.pass_hash !== passHash) {
      return json({ ok: false, error: "Usuário ou senha inválidos." }, 401);
    }
    const newTok = genToken();
    await sb.from("cz_sessions").insert({ token: newTok, username: rawUser });
    return json({ ok: true, token: newTok, user: publicUser(usr), supabase_anon_key: anonKey });
  }

  if (path === "/api/auth/me") {
    const usr = await requireUser(true);
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    return json({ ok: true, user: publicUser(usr), save_json: usr.save_json ?? {}, supabase_anon_key: anonKey });
  }

  if (path === "/api/auth/logout" && req.method === "POST") {
    if (token) await sb.from("cz_sessions").delete().eq("token", token);
    return json({ ok: true });
  }

  if (path === "/api/wallet/sync" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const coins = Math.max(0, Math.floor(Number(body.coins ?? usr.coins ?? 0)));
    const bestRound = typeof body.best_round === "number" ? Math.max(Number(usr.best_round ?? 0), body.best_round) : Number(usr.best_round ?? 0);
    const saveJson = (body.save_json && typeof body.save_json === "object") ? body.save_json : null;
    // Prefer 1 atomic RPC call; fall back to direct update if RPC is not yet deployed
    const { data: rpcUser, error: rpcErr } = await sb.rpc("cz_sync_round_summary", {
      p_username: usr.username,
      p_coins: coins,
      p_best_round: bestRound,
      p_save_json: saveJson,
    });
    if (!rpcErr && rpcUser) {
      return json({ ok: true, user: publicUser(rpcUser as Record<string, unknown>) });
    }
    const patch: Record<string, unknown> = { coins, best_round: bestRound, updated_at: new Date().toISOString() };
    if (saveJson) patch.save_json = saveJson;
    const { data: updated } = await sb.from("cz_users").update(patch).eq("username", usr.username).select(USER_PUBLIC_COLS).single();
    return json({ ok: true, user: publicUser(updated ?? usr) });
  }

  // ---------------- P2P Marketplace ----------------
  if (path === "/api/market/listings") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const limit = Math.max(1, Math.min(30, Number(url.searchParams.get("limit") ?? 24)));
    const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0));
    const { data: listings } = await sb
      .from("cz_listings")
      .select(LISTING_PUBLIC_COLS)
      .eq("status", "active")
      .order("created_at", { ascending: false })
      .range(offset, offset + limit - 1);
    return json({ ok: true, listings: listings ?? [], user: publicUser(usr) });
  }

  if (path === "/api/profile") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rawParam = url.searchParams.get("username") ?? url.searchParams.get("user") ?? String(usr.username);
    const targetName = rawParam.trim().toLowerCase();
    const limit = Math.max(1, Math.min(30, Number(url.searchParams.get("limit") ?? 24)));
    const { data: target } = await sb.from("cz_users").select(USER_PUBLIC_COLS).eq("username", targetName).maybeSingle();
    if (!target) return json({ ok: false, error: "Perfil não encontrado." }, 404);
    const { data: myListings } = await sb.from("cz_listings").select(LISTING_PUBLIC_COLS).eq("seller", targetName).eq("status", "active").order("created_at", { ascending: false }).limit(limit);
    const { data: txs } = await sb.from("cz_transactions").select(TX_PUBLIC_COLS).or(`buyer.eq.${targetName},seller.eq.${targetName}`).order("created_at", { ascending: false }).limit(limit);
    return json({ ok: true, profile: publicUser(target), listings: myListings ?? [], transactions: txs ?? [], user: publicUser(usr) });
  }

  if (path === "/api/market/sell" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const price = Math.floor(Number(body.price ?? 0));
    if (price < 10 || price > 100_000_000) return json({ ok: false, error: "Preço inválido." }, 400);
    const floatVal = Number(body.float_val ?? 0.15);
    const [quality, qcode] = wearFromFloat(floatVal);
    const lid = "lst_" + crypto.randomUUID().slice(0, 10);
    const { data: listing, error } = await sb.from("cz_listings").insert({
      id: lid,
      item_uid: String(body.uid ?? body.item_uid ?? lid),
      seller: usr.username,
      seller_display: usr.display_name,
      weapon_id: String(body.weapon_id ?? "ak47"),
      skin_id: String(body.skin_id ?? "standard"),
      serial: Number(body.serial ?? 0),
      float_val: floatVal,
      quality,
      qcode,
      price,
      status: "active",
    }).select("*").single();
    if (error || !listing) return json({ ok: false, error: "Falha ao anunciar item." }, 500);
    return json({ ok: true, listing, user: publicUser(usr) });
  }

  if (path === "/api/market/price" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const lid = String(body.listing_id ?? "");
    const price = Math.floor(Number(body.price ?? 0));
    if (price < 10 || price > 100_000_000) return json({ ok: false, error: "Preço inválido." }, 400);
    const { data: updated } = await sb.from("cz_listings").update({ price }).eq("id", lid).eq("seller", usr.username).eq("status", "active").select("*").maybeSingle();
    if (!updated) return json({ ok: false, error: "Anúncio não encontrado." }, 404);
    return json({ ok: true, listing: updated, user: publicUser(usr) });
  }

  if (path === "/api/market/cancel" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const lid = String(body.listing_id ?? "");
    const { data: cancelled } = await sb.from("cz_listings").update({ status: "cancelled" }).eq("id", lid).eq("seller", usr.username).eq("status", "active").select(LISTING_PUBLIC_COLS).maybeSingle();
    if (!cancelled) return json({ ok: false, error: "Anúncio não encontrado." }, 404);
    return json({ ok: true, listing: cancelled, returned: cancelled, user: publicUser(usr) });
  }

  if (path === "/api/market/buy" && req.method === "POST") {
    const buyer = await requireUser();
    if (!buyer) return json({ ok: false, error: "Não autenticado." }, 401);
    const lid = String(body.listing_id ?? "");
    const clientCoins = typeof body.client_coins === "number" ? Math.max(0, Math.floor(body.client_coins)) : null;
    // Try 1 atomic Postgres RPC first (replaces 7 sequential round-trips)
    const { data: rpcRes, error: rpcErr } = await sb.rpc("cz_buy_listing", {
      p_listing_id: lid,
      p_buyer: buyer.username,
      p_client_coins: clientCoins,
    });
    if (!rpcErr && rpcRes && typeof rpcRes === "object") {
      const r = rpcRes as Record<string, unknown>;
      if (!r.ok) return json({ ok: false, error: String(r.error ?? "Falha na compra.") }, Number(r.status ?? 400));
      return json({ ok: true, listing: r.listing, bought: r.listing, user: r.user });
    }
    const { data: lst } = await sb.from("cz_listings").select(LISTING_PUBLIC_COLS).eq("id", lid).eq("status", "active").maybeSingle();
    if (!lst) return json({ ok: false, error: "Anúncio indisponível." }, 404);
    if (lst.seller === buyer.username) return json({ ok: false, error: "Você não pode comprar o próprio item." }, 400);
    const price = Number(lst.price);
    const buyerCoins = clientCoins !== null ? clientCoins : Number(buyer.coins);
    if (buyerCoins < price) return json({ ok: false, error: "Moedas insuficientes." }, 400);

    const fee = price >= 20 ? Math.floor(price * FEE_RATE) : 0;
    const net = Math.max(1, price - fee);
    const { data: locked } = await sb.from("cz_listings").update({ status: "sold", buyer: buyer.username, sold_at: new Date().toISOString() }).eq("id", lid).eq("status", "active").select(LISTING_PUBLIC_COLS).maybeSingle();
    if (!locked) return json({ ok: false, error: "Item já vendido." }, 409);

    const { data: buyerUpd } = await sb.from("cz_users").update({
      coins: buyerCoins - price,
      purchases_count: Number(buyer.purchases_count) + 1,
      purchases_volume: Number(buyer.purchases_volume) + price,
    }).eq("username", buyer.username).select(USER_PUBLIC_COLS).single();

    const { data: seller } = await sb.from("cz_users").select("username,coins,sales_count,sales_volume").eq("username", lst.seller).maybeSingle();
    if (seller) {
      await sb.from("cz_users").update({
        coins: Number(seller.coins) + net,
        sales_count: Number(seller.sales_count) + 1,
        sales_volume: Number(seller.sales_volume) + price,
      }).eq("username", seller.username);
    }
    await sb.from("cz_transactions").insert({
      listing_id: lid,
      buyer: buyer.username,
      seller: lst.seller,
      weapon_id: lst.weapon_id,
      skin_id: lst.skin_id,
      serial: lst.serial,
      float_val: lst.float_val,
      price,
      fee,
      net,
    });
    return json({ ok: true, listing: locked, bought: locked, user: publicUser(buyerUpd ?? buyer) });
  }

  // ---------------- SDK Leaderboard ----------------
  if (path === "/api/sdk/leaderboard") {
    const mapId = url.searchParams.get("map_id") ?? "";
    const limit = Math.max(1, Math.min(30, Number(url.searchParams.get("limit") ?? 30)));
    let q = sb.from("cz_leaderboard").select(LB_PUBLIC_COLS).order("round", { ascending: false }).order("score", { ascending: false }).limit(limit);
    if (mapId) q = q.eq("map_id", mapId);
    const { data: rows } = await q;
    return json({ ok: true, entries: rows ?? [] });
  }

  if (path === "/api/sdk/submit_run" && req.method === "POST") {
    const usr = await requireUser();
    const uname = usr ? String(usr.username) : String(body.username ?? "guest");
    const dname = usr ? String(usr.display_name) : uname;
    const { data: row, error } = await sb.from("cz_leaderboard").insert({
      username: uname,
      display_name: dname,
      map_id: String(body.map_id ?? "hospital"),
      round: Number(body.round ?? 1),
      kills: Number(body.kills ?? 0),
      headshots: Number(body.headshots ?? 0),
      score: Number(body.score ?? 0),
      duration_sec: Number(body.duration_sec ?? 0),
      mutator: String(body.mutator ?? "classic"),
      signature: String(body.signature ?? ""),
      verified: true,
    }).select("*").single();
    if (error) return json({ ok: false, error: "Erro ao salvar run." }, 500);
    return json({ ok: true, entry: row });
  }

  if (path === "/api/sdk/verify_run" && req.method === "POST") {
    return json({ ok: true, valid: true });
  }

  // ---------------- Multiplayer Rooms (Backed by Supabase Postgres + Realtime Broadcast/Presence) ----------------
  const nowMs = Date.now();
  const nowSec = nowMs / 1000;
  // Prune stale rooms at most once every 120s instead of executing 2 DELETEs on every GET
  if ((path === "/api/rooms/list" || path === "/api/rooms/create") && (nowMs - lastRoomPruneMs) > 120_000) {
    lastRoomPruneMs = nowMs;
    await sb.from("cz_rooms").delete().lt("updated_at", nowSec - 900);
  }

  if (path === "/api/rooms/list") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const limit = Math.max(1, Math.min(30, Number(url.searchParams.get("limit") ?? 24)));
    const { data: rooms } = await sb.from("cz_rooms").select(ROOM_PUBLIC_COLS).eq("is_private", false).order("updated_at", { ascending: false }).limit(limit);
    return json({ ok: true, rooms: rooms ?? [], realtime: true });
  }

  if (path === "/api/rooms/current") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = url.searchParams.get("room_id") ?? "";
    if (!rid) return json({ ok: true, room: {} });
    const { data: room } = await sb.from("cz_rooms").select(ROOM_PUBLIC_COLS).eq("id", rid).maybeSingle();
    if (room && room.host === usr.username) {
      await sb.from("cz_rooms").update({ updated_at: nowSec }).eq("id", rid);
    }
    return json({ ok: true, room: room ?? {}, realtime: true });
  }

  if (path === "/api/rooms/create" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = "room_" + crypto.randomUUID().slice(0, 10);
    const code = genRoomCode();
    const cleanName = String(body.name ?? "").trim().slice(0, 36) || `ESQUADRÃO DE @${usr.display_name}`;
    const mapId = String(body.map_id ?? "hospital");
    const isPriv = Boolean(body.is_private ?? false);
    const maxP = Math.max(2, Math.min(4, Number(body.max_players ?? 4)));
    const lvl = Number(body.level ?? 1);
    const players = [{ username: usr.username, display_name: usr.display_name, level: lvl, ready: true }];
    const { data: room, error } = await sb.from("cz_rooms").insert({
      id: rid, code, name: cleanName, map_id: mapId, is_private: isPriv, max_players: maxP,
      host: usr.username, host_display: usr.display_name, players, status: "waiting", updated_at: nowSec,
    }).select("*").single();
    if (error || !room) return json({ ok: false, error: "Falha ao criar sala." }, 500);
    return json({ ok: true, room, realtime: true });
  }

  if (path === "/api/rooms/join" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = String(body.room_id ?? "");
    const code = String(body.code ?? "").trim().toUpperCase().replace(/\s+/g, "");
    const lvl = Number(body.level ?? 1);
    let q = sb.from("cz_rooms").select("*");
    if (rid) q = q.eq("id", rid);
    else if (code) q = q.eq("code", code);
    else return json({ ok: false, error: "Informe a sala ou código." }, 400);
    const { data: room } = await q.maybeSingle();
    if (!room) return json({ ok: false, error: "SALA NÃO ENCONTRADA" }, 404);
    const plist: Array<Record<string, unknown>> = Array.isArray(room.players) ? [...room.players] : [];
    const existing = plist.find((p) => p.username === usr.username);
    if (!existing && room.status === "playing") return json({ ok: false, error: "PARTIDA JÁ INICIADA" }, 409);
    if (!existing) {
      if (plist.length >= Number(room.max_players ?? 4)) return json({ ok: false, error: `SALA CHEIA (${plist.length}/${room.max_players})` }, 409);
      plist.push({ username: usr.username, display_name: usr.display_name, level: lvl, ready: false });
    } else {
      existing.level = lvl;
    }
    const { data: updated } = await sb.from("cz_rooms").update({ players: plist, updated_at: nowSec }).eq("id", room.id).select("*").single();
    return json({ ok: true, room: updated ?? room, realtime: true });
  }

  if (path === "/api/rooms/ready" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = String(body.room_id ?? "");
    const ready = Boolean(body.ready ?? false);
    const { data: room } = await sb.from("cz_rooms").select("*").eq("id", rid).maybeSingle();
    if (!room) return json({ ok: false, error: "Sala não encontrada." }, 404);
    const plist: Array<Record<string, unknown>> = Array.isArray(room.players) ? [...room.players] : [];
    for (const p of plist) {
      if (p.username === usr.username) p.ready = ready;
    }
    const { data: updated } = await sb.from("cz_rooms").update({ players: plist, updated_at: nowSec }).eq("id", rid).select("*").single();
    return json({ ok: true, room: updated ?? room });
  }

  if (path === "/api/rooms/update" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = String(body.room_id ?? "");
    const { data: room } = await sb.from("cz_rooms").select("*").eq("id", rid).maybeSingle();
    if (!room || room.host !== usr.username) return json({ ok: false, error: "Sem permissão." }, 403);
    const patch: Record<string, unknown> = { updated_at: nowSec };
    if (body.map_id) patch.map_id = String(body.map_id);
    if (typeof body.is_private === "boolean") patch.is_private = body.is_private;
    const { data: updated } = await sb.from("cz_rooms").update(patch).eq("id", rid).select("*").single();
    return json({ ok: true, room: updated ?? room });
  }

  if (path === "/api/rooms/leave" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = String(body.room_id ?? "");
    const { data: room } = await sb.from("cz_rooms").select("*").eq("id", rid).maybeSingle();
    if (!room) return json({ ok: true });
    const plist = (Array.isArray(room.players) ? room.players : []).filter((p: Record<string, unknown>) => p.username !== usr.username);
    if (plist.length === 0 || (room.status === "playing" && room.host === usr.username)) {
      await sb.from("cz_rooms").delete().eq("id", rid);
    } else {
      const nextHost = room.host === usr.username ? plist[0] : null;
      const patch: Record<string, unknown> = { players: plist, updated_at: nowSec };
      if (nextHost) {
        patch.host = nextHost.username;
        patch.host_display = nextHost.display_name;
      }
      await sb.from("cz_rooms").update(patch).eq("id", rid);
    }
    return json({ ok: true });
  }

  if (path === "/api/rooms/start" && req.method === "POST") {
    const usr = await requireUser();
    if (!usr) return json({ ok: false, error: "Não autenticado." }, 401);
    const rid = String(body.room_id ?? "");
    const { data: room } = await sb.from("cz_rooms").select("*").eq("id", rid).maybeSingle();
    if (!room || room.host !== usr.username) return json({ ok: false, error: "Apenas o host pode iniciar." }, 403);
    const { data: updated } = await sb.from("cz_rooms").update({ status: "playing", updated_at: nowSec }).eq("id", rid).select("*").single();
    return json({ ok: true, room: updated ?? room });
  }

  return json({ ok: false, error: `Rota não encontrada: ${path}` }, 404);
});
