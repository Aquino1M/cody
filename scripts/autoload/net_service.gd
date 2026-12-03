extends Node

signal rooms_updated()
signal room_changed(room: Dictionary)
signal lobby_member_event(kind: String, username: String)
signal match_start_requested(map_id: String)
signal peer_state_received(username: String, state: Dictionary)
signal peer_shot_received(username: String, data: Dictionary)
signal world_state_received(state: Dictionary)
signal door_buy_requested(zone: String)
signal zombie_hit_requested(z_idx: int, dmg: float, is_head: bool, effect: String, wep_id: String, attacker_name: String)
signal zombie_died_received(z_id: int, pos: Vector3)
signal player_damage_received(target_user: String, dmg: float, from_pos: Vector3)
signal powerup_received(pid: String, by_user: String)
signal revive_received(target_user: String, reviver: String)

var cached_rooms: Array[Dictionary] = []
var current_room: Dictionary = {}
var ws_port: int = 8061
var lobby_ping_ms: int = 0
var ws_ping_ms: int = 0
var p2p_ping_ms: int = 0
var p2p_active: bool = false
var _ping_busy: bool = false
var _hb_sent_ms: int = 0
var _hb_pending_ref: String = ""
var _ws_reconnect_timer: float = 0.0
var _ws_joined: bool = false
var _ws_joined_room_id: String = ""
var _rtc_bootstrapped: bool = false
var _rtc_hello_timer: float = 0.0
var _rtc_ping_timer: float = 0.0
var _match_hb_timer: float = 0.0
var _unload_hooked: bool = false

func measure_ping() -> void:
	if _ping_busy or DisplayServer.get_name() == "headless":
		return
	if not MarketService.is_logged_in() and not is_multiplayer_match():
		return
	# Never hit HTTP /api/ping during active combat when WS/P2P ping or anon key is already available
	if MarketService.supabase_anon_key != "" and (is_multiplayer_match() or ws_ping_ms > 0 or p2p_ping_ms > 0):
		return
	_ping_busy = true
	var t0 := Time.get_ticks_msec()
	var parsed: Dictionary = await MarketService._http_request(HTTPClient.METHOD_GET, "/api/ping", {}, true, 2, 4.0)
	if not bool(parsed.get("_offline", false)) and bool(parsed.get("ok", false)):
		if ws_ping_ms <= 0 and p2p_ping_ms <= 0:
			lobby_ping_ms = clampi(Time.get_ticks_msec() - t0, 1, 999)
		if str(parsed.get("supabase_anon_key", "")) != "":
			MarketService.supabase_anon_key = str(parsed["supabase_anon_key"])
			if _ws == null:
				connect_ws()
	_ping_busy = false
var _ws: WebSocketPeer = null
var _ws_hello_sent: bool = false
var _ws_is_supabase: bool = false
var _phx_ref: int = 1
var _phx_hb_timer: float = 0.0
var _local_rooms: Dictionary = {}
var _last_poll_status: String = ""
var allow_headless_ws: bool = false

const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		disconnect_ws()

func is_in_room() -> bool:
	return not current_room.is_empty()

func is_multiplayer_match() -> bool:
	return is_in_room() and str(current_room.get("status", "")) == "playing"

func is_host() -> bool:
	if not is_in_room():
		return true
	return str(current_room.get("host", "")) == MarketService.get_username()

func get_room_id() -> String:
	return str(current_room.get("id", ""))

func get_room_code() -> String:
	return str(current_room.get("code", ""))

func _ws_url() -> String:
	if MarketService.is_supabase_backend():
		var host := MarketService.SUPABASE_URL.replace("https://", "").replace("http://", "").split("/")[0]
		return "wss://%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [host, MarketService.supabase_anon_key]
	var base := MarketService.api_base
	var host := "127.0.0.1"
	var scheme := "ws"
	if base.begins_with("https://"):
		scheme = "wss"
		host = base.substr(8).split("/")[0].split(":")[0]
	elif base.begins_with("http://"):
		host = base.substr(7).split("/")[0].split(":")[0]
	return "%s://%s:%d" % [scheme, host, ws_port]

func connect_ws() -> void:
	if OS.has_feature("headless") and not allow_headless_ws:
		return
	if MarketService.server_mode == "local_node":
		return
	if MarketService.is_supabase_backend() and MarketService.supabase_anon_key == "":
		return
	if _ws != null and (_ws.get_ready_state() == WebSocketPeer.STATE_OPEN or _ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING):
		# If standby WS is already open and we just entered a room, join the room topic immediately
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _ws_is_supabase and is_in_room() and _ws_joined_room_id != get_room_id():
			_join_current_room_topic()
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 262144
	_ws.outbound_buffer_size = 262144
	_ws_hello_sent = false
	_ws_joined = false
	_ws_joined_room_id = ""
	_ws_is_supabase = MarketService.is_supabase_backend()
	_phx_ref = 1
	_phx_hb_timer = 0.0
	_hb_pending_ref = ""
	_ws.connect_to_url(_ws_url())

func _sync_web_unload_leave() -> void:
	if not OS.has_feature("web"):
		return
	if not _unload_hooked:
		_unload_hooked = true
		JavaScriptBridge.eval("""
		(function(){
		  if (window.__codyUnloadHook) return;
		  window.__codyUnloadHook = true;
		  window.addEventListener('pagehide', function(){
		    var info = window.__codyLeaveInfo;
		    if (!info || !info.room_id || !info.token) return;
		    try {
		      fetch(info.url, {
		        method: 'POST', keepalive: true,
		        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + info.token},
		        body: JSON.stringify({room_id: info.room_id})
		      });
		    } catch(e){}
		  });
		})();
		""", true)
	if is_in_room() and MarketService.server_mode != "local_node" and MarketService.auth_token != "":
		var payload := JSON.stringify({"url": MarketService.api_base + "/api/rooms/leave", "token": MarketService.auth_token, "room_id": get_room_id()})
		JavaScriptBridge.eval("window.__codyLeaveInfo = " + payload + ";", true)
	else:
		JavaScriptBridge.eval("window.__codyLeaveInfo = null;", true)

func _join_current_room_topic() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _ws_is_supabase or not is_in_room():
		return
	var rid := get_room_id()
	if rid == "" or _ws_joined_room_id == rid:
		return
	_ws_joined_room_id = rid
	_ws_joined = false
	var join_pkt := {
		"topic": "realtime:room:" + rid,
		"event": "phx_join",
		"payload": {
			"config": {
				"broadcast": {"self": false, "ack": false},
				"presence": {"key": MarketService.get_username()},
			}
		},
		"ref": _next_phx_ref(),
	}
	_ws.send_text(JSON.stringify(join_pkt))
	_ensure_web_rtc_bridge()

func _track_presence() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _ws_is_supabase or _ws_joined_room_id == "":
		return
	var pkt := {
		"topic": "realtime:room:" + _ws_joined_room_id,
		"event": "presence",
		"payload": {
			"type": "presence",
			"event": "track",
			"payload": {
				"username": MarketService.get_username(),
				"display_name": MarketService.get_display_name(),
				"ready": is_local_ready(),
				"in_match": is_multiplayer_match(),
			},
		},
		"ref": _next_phx_ref(),
	}
	_ws.send_text(JSON.stringify(pkt))

func disconnect_ws() -> void:
	_close_web_rtc()
	if _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _ws_is_supabase and _ws_joined_room_id != "":
			_ws.send_text(JSON.stringify({
				"topic": "realtime:room:" + _ws_joined_room_id,
				"event": "phx_leave",
				"payload": {},
				"ref": _next_phx_ref(),
			}))
		_ws.close()
	_ws = null
	_ws_hello_sent = false
	_ws_joined = false
	_ws_joined_room_id = ""
	_ws_is_supabase = false
	ws_ping_ms = 0
	p2p_ping_ms = 0
	p2p_active = false
	_hb_pending_ref = ""

func _ensure_web_rtc_bridge() -> void:
	if not OS.has_feature("web") or _rtc_bootstrapped:
		return
	_rtc_bootstrapped = true
	var js := """
	(function(){
	  if (window.__codyRTC) return;
	  const cfg = {iceServers:[{urls:'stun:stun.l.google.com:19302'},{urls:'stun:stun1.l.google.com:19302'},{urls:'stun:stun.cloudflare.com:3478'}]};
	  const peers = {};
	  const sigQ = [];
	  const msgQ = [];
	  let p2pPing = 0;
	  function setupDC(pid, dc){
	    peers[pid].dc = dc;
	    dc.onopen = () => { peers[pid].open = true; };
	    dc.onclose = () => { if(peers[pid]) peers[pid].open = false; };
	    dc.onerror = () => { if(peers[pid]) peers[pid].open = false; };
	    dc.onmessage = (ev) => {
	      try {
	        const m = JSON.parse(ev.data);
	        if (m && m.op === 'rtc_ping') {
	          if (dc.readyState === 'open') dc.send(JSON.stringify({op:'rtc_pong', t:m.t}));
	          return;
	        }
	        if (m && m.op === 'rtc_pong') {
	          p2pPing = Math.max(1, Math.min(999, Math.round(performance.now() - m.t)));
	          return;
	        }
	        if (msgQ.length < 240) msgQ.push(ev.data);
	      } catch(e){}
	    };
	  }
	  function getOrCreate(pid, me){
	    if (peers[pid] && peers[pid].pc && peers[pid].pc.connectionState !== 'failed' && peers[pid].pc.connectionState !== 'closed') return peers[pid];
	    const pc = new RTCPeerConnection(cfg);
	    peers[pid] = {pc, dc:null, open:false};
	    pc.onicecandidate = (e) => { if (e.candidate) sigQ.push(JSON.stringify({op:'rtc_ice', user:me, to:pid, cand:e.candidate})); };
	    pc.ondatachannel = (e) => setupDC(pid, e.channel);
	    return peers[pid];
	  }
	  window.__codyRTC = {
	    makeOffer: async function(pid, me){
	      const p = getOrCreate(pid, me);
	      if (!p.dc) setupDC(pid, p.pc.createDataChannel('fast', {ordered:false, maxRetransmits:0}));
	      const off = await p.pc.createOffer();
	      await p.pc.setLocalDescription(off);
	      sigQ.push(JSON.stringify({op:'rtc_offer', user:me, to:pid, sdp:off}));
	    },
	    onOffer: async function(pid, me, sdp){
	      const p = getOrCreate(pid, me);
	      await p.pc.setRemoteDescription(new RTCSessionDescription(sdp));
	      const ans = await p.pc.createAnswer();
	      await p.pc.setLocalDescription(ans);
	      sigQ.push(JSON.stringify({op:'rtc_answer', user:me, to:pid, sdp:ans}));
	    },
	    onAnswer: async function(pid, sdp){
	      const p = peers[pid];
	      if (p && p.pc) await p.pc.setRemoteDescription(new RTCSessionDescription(sdp));
	    },
	    onIce: async function(pid, cand){
	      const p = peers[pid];
	      if (p && p.pc) { try { await p.pc.addIceCandidate(new RTCIceCandidate(cand)); } catch(e){} }
	    },
	    sendFast: function(txt){
	      let sent = 0;
	      for (const k in peers) {
	        const p = peers[k];
	        if (p && p.dc && p.dc.readyState === 'open') { try { p.dc.send(txt); sent++; } catch(e){} }
	      }
	      return sent;
	    },
	    pingPeers: function(){
	      const pkt = JSON.stringify({op:'rtc_ping', t:performance.now()});
	      for (const k in peers) {
	        const p = peers[k];
	        if (p && p.dc && p.dc.readyState === 'open') { try { p.dc.send(pkt); } catch(e){} }
	      }
	    },
	    getPing: function(){ return p2pPing; },
	    openCount: function(){ let c=0; for(const k in peers){ if(peers[k] && peers[k].open) c++; } return c; },
	    drainSignals: function(){ if(!sigQ.length) return ''; const out = JSON.stringify(sigQ); sigQ.length = 0; return out; },
	    drainMsgs: function(){ if(!msgQ.length) return ''; const out = JSON.stringify(msgQ); msgQ.length = 0; return out; },
	    closeAll: function(){ for(const k in peers){ try{peers[k].pc.close();}catch(e){} delete peers[k]; } sigQ.length=0; msgQ.length=0; p2pPing=0; }
	  };
	})();
	"""
	JavaScriptBridge.eval(js, true)

func _close_web_rtc() -> void:
	if OS.has_feature("web") and _rtc_bootstrapped:
		JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.closeAll();", true)
	p2p_active = false
	p2p_ping_ms = 0

func _next_phx_ref() -> String:
	_phx_ref += 1
	return str(_phx_ref)

func _send_ws_heartbeat() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not _ws_is_supabase:
		return
	var r := _next_phx_ref()
	_hb_pending_ref = r
	_hb_sent_ms = Time.get_ticks_msec()
	_ws.send_text(JSON.stringify({"topic": "phoenix", "event": "heartbeat", "payload": {}, "ref": r}))

func _process(delta: float) -> void:
	if _ws == null:
		if is_in_room() and MarketService.server_mode != "local_node" and MarketService.supabase_anon_key != "":
			_ws_reconnect_timer += delta
			if _ws_reconnect_timer >= 1.2:
				_ws_reconnect_timer = 0.0
				connect_ws()
		return
	_ws_reconnect_timer = 0.0
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _ws_hello_sent:
			_ws_hello_sent = true
			if _ws_is_supabase:
				_send_ws_heartbeat()
				if is_in_room():
					_join_current_room_topic()
			else:
				_ws_joined = true
				send_ws({"op": "hello", "room_id": get_room_id(), "user": MarketService.get_username(), "token": MarketService.auth_token})
		if _ws_is_supabase:
			if is_in_room() and _ws_joined_room_id != get_room_id():
				_join_current_room_topic()
			_phx_hb_timer += delta
			if _phx_hb_timer >= 15.0:
				_phx_hb_timer = 0.0
				_send_ws_heartbeat()
		# Keep room alive via Realtime Presence/Broadcast instead of hitting Postgres every 25s
		if is_multiplayer_match() and is_host() and _ws_joined:
			_match_hb_timer += delta
			if _match_hb_timer >= 30.0:
				_match_hb_timer = 0.0
				_track_presence()
		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet().get_string_from_utf8()
			var parsed = JSON.parse_string(pkt)
			if typeof(parsed) == TYPE_DICTIONARY:
				if _ws_is_supabase:
					var ev := str(parsed.get("event", ""))
					if ev == "phx_reply":
						if str(parsed.get("topic", "")).begins_with("realtime:room:"):
							_ws_joined = true
							_track_presence()
							if OS.has_feature("web") and not is_host():
								_send_ws_relay({"op": "rtc_hello", "user": MarketService.get_username()})
						if _hb_pending_ref != "" and str(parsed.get("ref", "")) == _hb_pending_ref:
							ws_ping_ms = clampi(Time.get_ticks_msec() - _hb_sent_ms, 1, 999)
							if not p2p_active or p2p_ping_ms <= 0:
								lobby_ping_ms = ws_ping_ms
							_hb_pending_ref = ""
					elif ev == "presence_diff":
						var pd: Variant = parsed.get("payload", {})
						if typeof(pd) == TYPE_DICTIONARY:
							for ju in (pd.get("joins", {}) as Dictionary).keys():
								if str(ju) != "" and str(ju) != MarketService.get_username():
									emit_signal("lobby_member_event", "joined", str(ju))
							for lu in (pd.get("leaves", {}) as Dictionary).keys():
								if str(lu) != "" and str(lu) != MarketService.get_username():
									emit_signal("lobby_member_event", "left", str(lu))
					elif ev == "broadcast":
						var p1 = parsed.get("payload", {})
						if typeof(p1) == TYPE_DICTIONARY and typeof(p1.get("payload", null)) == TYPE_DICTIONARY:
							_handle_ws_msg(p1["payload"] as Dictionary)
				else:
					_handle_ws_msg(parsed)
		# Pump WebRTC P2P UDP direct bridge on Web
		if OS.has_feature("web") and _rtc_bootstrapped and is_in_room():
			var sig_raw = JavaScriptBridge.eval("window.__codyRTC ? window.__codyRTC.drainSignals() : ''", true)
			if typeof(sig_raw) == TYPE_STRING and sig_raw != "":
				var sigs = JSON.parse_string(sig_raw)
				if typeof(sigs) == TYPE_ARRAY:
					for s_str in sigs:
						var s_obj = JSON.parse_string(str(s_str))
						if typeof(s_obj) == TYPE_DICTIONARY:
							_send_ws_relay(s_obj)
			var msg_raw = JavaScriptBridge.eval("window.__codyRTC ? window.__codyRTC.drainMsgs() : ''", true)
			if typeof(msg_raw) == TYPE_STRING and msg_raw != "":
				var msgs = JSON.parse_string(msg_raw)
				if typeof(msgs) == TYPE_ARRAY:
					for m_str in msgs:
						var m_obj = JSON.parse_string(str(m_str))
						if typeof(m_obj) == TYPE_DICTIONARY:
							_handle_ws_msg(m_obj)
			var open_n := int(JavaScriptBridge.eval("window.__codyRTC ? window.__codyRTC.openCount() : 0", true))
			p2p_active = open_n > 0
			if p2p_active:
				_rtc_ping_timer += delta
				if _rtc_ping_timer >= 2.0:
					_rtc_ping_timer = 0.0
					JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.pingPeers();", true)
				var pp := int(JavaScriptBridge.eval("window.__codyRTC ? window.__codyRTC.getPing() : 0", true))
				if pp > 0:
					p2p_ping_ms = pp
					lobby_ping_ms = pp
			elif not is_host() and _ws_joined:
				_rtc_hello_timer += delta
				if _rtc_hello_timer >= 3.0:
					_rtc_hello_timer = 0.0
					_send_ws_relay({"op": "rtc_hello", "user": MarketService.get_username()})
	elif st == WebSocketPeer.STATE_CLOSED:
		_ws = null
		_ws_hello_sent = false
		_ws_joined = false
		_ws_joined_room_id = ""

func _send_ws_relay(msg: Dictionary) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if _ws_is_supabase:
		if not is_in_room():
			return
		var env := {
			"topic": "realtime:room:" + get_room_id(),
			"event": "broadcast",
			"payload": {"type": "broadcast", "event": "game_msg", "payload": msg},
			"ref": _next_phx_ref(),
		}
		_ws.send_text(JSON.stringify(env))
	else:
		_ws.send_text(JSON.stringify(msg))

func send_ws(msg: Dictionary) -> void:
	var op := str(msg.get("op", ""))
	# High-frequency realtime packets fly directly over WebRTC P2P UDP (1-20ms) when connected!
	if p2p_active and OS.has_feature("web") and op in ["player_state", "world_state", "shoot", "hit_zombie", "zombie_die", "player_dmg", "powerup"]:
		var sent := int(JavaScriptBridge.eval("window.__codyRTC ? window.__codyRTC.sendFast(%s) : 0" % JSON.stringify(JSON.stringify(msg)), true))
		var expected := maxi(1, current_room.get("players", []).size() - 1)
		if sent >= expected:
			return
	_send_ws_relay(msg)

func _handle_ws_msg(msg: Dictionary) -> void:
	var op := str(msg.get("op", ""))
	var sender := str(msg.get("user", ""))
	if sender == MarketService.get_username() and op != "world_state":
		return
	match op:
		"rtc_hello":
			if OS.has_feature("web") and is_host() and sender != "":
				_ensure_web_rtc_bridge()
				JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.makeOffer(%s, %s);" % [JSON.stringify(sender), JSON.stringify(MarketService.get_username())], true)
		"rtc_offer":
			if OS.has_feature("web") and str(msg.get("to", "")) == MarketService.get_username() and sender != "":
				_ensure_web_rtc_bridge()
				JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.onOffer(%s, %s, %s);" % [JSON.stringify(sender), JSON.stringify(MarketService.get_username()), JSON.stringify(msg.get("sdp", {}))], true)
		"rtc_answer":
			if OS.has_feature("web") and str(msg.get("to", "")) == MarketService.get_username() and sender != "":
				JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.onAnswer(%s, %s);" % [JSON.stringify(sender), JSON.stringify(msg.get("sdp", {}))], true)
		"rtc_ice":
			if OS.has_feature("web") and str(msg.get("to", "")) == MarketService.get_username() and sender != "":
				JavaScriptBridge.eval("window.__codyRTC && window.__codyRTC.onIce(%s, %s);" % [JSON.stringify(sender), JSON.stringify(msg.get("cand", {}))], true)
		"player_state":
			emit_signal("peer_state_received", sender, msg)
		"shoot":
			emit_signal("peer_shot_received", sender, msg)
		"world_state":
			if not is_host():
				emit_signal("world_state_received", msg)
		"buy_door":
			if is_host():
				emit_signal("door_buy_requested", str(msg.get("zone", "")))
		"hit_zombie":
			if is_host():
				emit_signal(
					"zombie_hit_requested",
					int(msg.get("z_idx", -1)),
					float(msg.get("dmg", 0.0)),
					bool(msg.get("is_head", false)),
					str(msg.get("effect", "normal")),
					str(msg.get("wep_id", "pistol")),
					sender
				)
		"start_match":
			if not is_host():
				current_room["status"] = "playing"
				emit_signal("match_start_requested", str(msg.get("map_id", current_room.get("map_id", "hospital"))))
		"revive":
			emit_signal("revive_received", str(msg.get("target", "")), sender)
		"zombie_die":
			if not is_host():
				emit_signal("zombie_died_received", int(msg.get("id", 0)), Vector3(float(msg.get("x", 0.0)), float(msg.get("y", 0.0)), float(msg.get("z", 0.0))))
		"player_dmg":
			var fa: Array = msg.get("from", [0.0, 0.0, 0.0])
			var fp := Vector3(float(fa[0]), float(fa[1]), float(fa[2])) if fa.size() >= 3 else Vector3.ZERO
			emit_signal("player_damage_received", str(msg.get("target", "")), float(msg.get("dmg", 0.0)), fp)
		"powerup":
			emit_signal("powerup_received", str(msg.get("pid", "")), sender)
		"lobby_sync":
			var rdata: Variant = msg.get("room", {})
			if typeof(rdata) == TYPE_DICTIONARY and not (rdata as Dictionary).is_empty():
				current_room = (rdata as Dictionary).duplicate(true)
				emit_signal("room_changed", current_room)

func _can_probe_http() -> bool:
	return not MarketService.auth_token.begins_with("loc_")

func _gen_room_code_6() -> String:
	for _attempt in 30:
		var c := ""
		for _j in 6:
			c += CODE_ALPHABET[randi() % CODE_ALPHABET.length()]
		var dup := false
		for r in _local_rooms.values():
			if str(r.get("code", "")) == c:
				dup = true
				break
		if not dup:
			return c
	return "Z9%04d" % (randi() % 8999 + 1000)

func _detect_member_events(old_room: Dictionary, new_room: Dictionary) -> void:
	if old_room.is_empty() or new_room.is_empty():
		return
	if str(old_room.get("id", "")) != str(new_room.get("id", "")):
		return
	var me := MarketService.get_username()
	var old_set: Dictionary = {}
	for p in old_room.get("players", []):
		old_set[str(p.get("username", ""))] = true
	var new_set: Dictionary = {}
	for p in new_room.get("players", []):
		var u := str(p.get("username", ""))
		new_set[u] = true
		if u != "" and u != me and not old_set.has(u):
			emit_signal("lobby_member_event", "joined", u)
	for ou in old_set.keys():
		if str(ou) != "" and str(ou) != me and not new_set.has(ou):
			emit_signal("lobby_member_event", "left", str(ou))

func is_local_ready() -> bool:
	if not is_in_room():
		return false
	var me := MarketService.get_username()
	for p in current_room.get("players", []):
		if str(p.get("username", "")) == me:
			return bool(p.get("ready", false))
	return false

func _prune_local_rooms() -> void:
	var now := Time.get_unix_time_from_system()
	var dead: Array[String] = []
	for rid in _local_rooms.keys():
		var r: Dictionary = _local_rooms[rid]
		var plist: Array = r.get("players", [])
		if plist.is_empty() or (now - float(r.get("updated_at", now)) > 1800.0):
			dead.append(str(rid))
	for dr in dead:
		_local_rooms.erase(dr)

func fetch_rooms() -> Dictionary:
	if not MarketService.is_logged_in():
		return {"ok": false, "error": "Faça login para procurar salas."}
	var t0 := Time.get_ticks_msec()
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_GET, "/api/rooms/list", {}, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if ws_ping_ms <= 0:
			lobby_ping_ms = maxi(1, Time.get_ticks_msec() - t0)
		if bool(resp.get("ok", false)):
			ws_port = int(resp.get("ws_port", 8061))
			cached_rooms.clear()
			for r in resp.get("rooms", []):
				if typeof(r) == TYPE_DICTIONARY:
					cached_rooms.append(r)
			emit_signal("rooms_updated")
		return resp
	lobby_ping_ms = 0
	_prune_local_rooms()
	cached_rooms.clear()
	for r in _local_rooms.values():
		if not bool(r.get("is_private", false)):
			cached_rooms.append(r)
	cached_rooms.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("updated_at", 0.0)) > float(b.get("updated_at", 0.0)))
	emit_signal("rooms_updated")
	return {"ok": true, "rooms": cached_rooms}

func create_room(room_name: String, map_id: String, is_private: bool = false, max_players: int = 4) -> Dictionary:
	if not MarketService.is_logged_in():
		return {"ok": false, "error": "Faça login para criar uma sala."}
	var lvl := int(GameData.save_data.get("level", 1))
	var payload := {"name": room_name, "map_id": map_id, "is_private": is_private, "max_players": clampi(max_players, 2, 4), "level": lvl}
	var t0 := Time.get_ticks_msec()
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/create", payload, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if ws_ping_ms <= 0:
			lobby_ping_ms = maxi(1, Time.get_ticks_msec() - t0)
		if bool(resp.get("ok", false)):
			ws_port = int(resp.get("ws_port", 8061))
			current_room = resp.get("room", {})
			_last_poll_status = str(current_room.get("status", "waiting"))
			_sync_web_unload_leave()
			connect_ws()
			emit_signal("room_changed", current_room)
		return resp
	lobby_ping_ms = 0
	var uname := MarketService.get_username()
	var dname := MarketService.get_display_name()
	_remove_local_user(uname)
	var rid := "room_local_%d_%d" % [Time.get_ticks_msec() % 100000, randi() % 900 + 100]
	var code := _gen_room_code_6()
	var clean_name := room_name.strip_edges()
	if clean_name == "":
		clean_name = "ESQUADRÃO DE @" + dname
	var r := {
		"id": rid, "code": code,
		"name": clean_name.substr(0, 36),
		"map_id": map_id, "is_private": is_private, "max_players": clampi(max_players, 2, 4),
		"host": uname, "host_display": dname,
		"players": [{"username": uname, "display_name": dname, "level": lvl, "ready": true}],
		"status": "waiting", "updated_at": Time.get_unix_time_from_system(),
	}
	_local_rooms[rid] = r
	current_room = r
	_last_poll_status = "waiting"
	emit_signal("room_changed", current_room)
	return {"ok": true, "room": current_room}

func join_room(room_id: String = "", code: String = "") -> Dictionary:
	if not MarketService.is_logged_in():
		return {"ok": false, "error": "Faça login para entrar em uma sala."}
	var norm_code := code.strip_edges().to_upper().replace(" ", "")
	var lvl := int(GameData.save_data.get("level", 1))
	var payload := {"room_id": room_id, "code": norm_code, "level": lvl}
	var t0 := Time.get_ticks_msec()
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/join", payload, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if ws_ping_ms <= 0:
			lobby_ping_ms = maxi(1, Time.get_ticks_msec() - t0)
		if bool(resp.get("ok", false)):
			ws_port = int(resp.get("ws_port", 8061))
			current_room = resp.get("room", {})
			_last_poll_status = str(current_room.get("status", "waiting"))
			_sync_web_unload_leave()
			connect_ws()
			emit_signal("room_changed", current_room)
		return resp
	lobby_ping_ms = 0
	var target: Dictionary = _local_rooms.get(room_id, {})
	if target.is_empty() and norm_code != "":
		for r in _local_rooms.values():
			if str(r.get("code", "")).to_upper() == norm_code:
				target = r
				break
	if target.is_empty():
		return {"ok": false, "error": "SALA NÃO ENCONTRADA"}
	var uname := MarketService.get_username()
	var dname := MarketService.get_display_name()
	var plist: Array = target.get("players", [])
	var exists := false
	for p in plist:
		if str(p.get("username", "")) == uname:
			exists = true
			p["level"] = lvl
			break
	if not exists and str(target.get("status", "waiting")) == "playing":
		return {"ok": false, "error": "PARTIDA JÁ INICIADA"}
	if not exists:
		if plist.size() >= int(target.get("max_players", 4)):
			return {"ok": false, "error": "SALA CHEIA (%d/%d)" % [plist.size(), int(target.get("max_players", 4))]}
		_remove_local_user(uname)
		plist.append({"username": uname, "display_name": dname, "level": lvl, "ready": false})
	target["updated_at"] = Time.get_unix_time_from_system()
	current_room = target
	_last_poll_status = str(current_room.get("status", "waiting"))
	emit_signal("room_changed", current_room)
	return {"ok": true, "room": current_room}

func set_ready(ready_on: bool) -> Dictionary:
	if not is_in_room():
		return {"ok": false, "error": "Você não está em uma sala."}
	var me := MarketService.get_username()
	for p in current_room.get("players", []):
		if str(p.get("username", "")) == me:
			p["ready"] = ready_on
			break
	current_room["updated_at"] = Time.get_unix_time_from_system()
	# Prefer Realtime Broadcast + Presence for ready state instead of Postgres writes when WS is active
	if _ws_joined and MarketService.server_mode != "local_node":
		_track_presence()
		send_ws({"op": "lobby_sync", "user": me, "room": current_room})
		emit_signal("room_changed", current_room)
		return {"ok": true, "room": current_room}
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/ready", {"room_id": get_room_id(), "ready": ready_on}, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if bool(resp.get("ok", false)):
			current_room = resp.get("room", current_room)
			emit_signal("room_changed", current_room)
		return resp
	emit_signal("room_changed", current_room)
	return {"ok": true, "room": current_room}

func update_room(map_id: String = "", priv_state: int = -1) -> Dictionary:
	if not is_in_room():
		return {"ok": false, "error": "Você não está em uma sala."}
	if not is_host():
		return {"ok": false, "error": "Apenas o Host pode alterar configurações."}
	var payload := {"room_id": get_room_id()}
	if map_id != "":
		payload["map_id"] = map_id
	if priv_state >= 0:
		payload["is_private"] = (priv_state == 1)
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/update", payload, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if bool(resp.get("ok", false)):
			current_room = resp.get("room", current_room)
			if _ws_joined:
				send_ws({"op": "lobby_sync", "user": MarketService.get_username(), "room": current_room})
			emit_signal("room_changed", current_room)
		return resp
	if map_id != "" and GameData.MAPS.has(map_id):
		current_room["map_id"] = map_id
	if priv_state >= 0:
		current_room["is_private"] = (priv_state == 1)
	current_room["updated_at"] = Time.get_unix_time_from_system()
	emit_signal("room_changed", current_room)
	return {"ok": true, "room": current_room}

func poll_current_room() -> Dictionary:
	if not is_in_room():
		return {"ok": false}
	var t0 := Time.get_ticks_msec()
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_GET, "/api/rooms/current?room_id=" + get_room_id().uri_encode(), {}, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if ws_ping_ms <= 0:
			lobby_ping_ms = maxi(1, Time.get_ticks_msec() - t0)
		if bool(resp.get("ok", false)):
			var prev := current_room.duplicate(true)
			current_room = resp.get("room", {})
			_detect_member_events(prev, current_room)
			emit_signal("room_changed", current_room)
			var st := str(current_room.get("status", "waiting"))
			if st == "playing" and _last_poll_status != "playing" and not is_host():
				_last_poll_status = "playing"
				emit_signal("match_start_requested", str(current_room.get("map_id", "hospital")))
			_last_poll_status = st
		else:
			current_room = {}
			disconnect_ws()
			emit_signal("room_changed", {})
		return resp
	return {"ok": true, "room": current_room}

func _remove_local_user(uname: String) -> void:
	var dead: Array[String] = []
	for rid in _local_rooms.keys():
		var r: Dictionary = _local_rooms[rid]
		var plist: Array = r.get("players", [])
		for i in range(plist.size() - 1, -1, -1):
			if str(plist[i].get("username", "")) == uname:
				plist.remove_at(i)
		if plist.is_empty():
			dead.append(str(rid))
		elif str(r.get("host", "")) == uname:
			r["host"] = str(plist[0].get("username", ""))
			r["host_display"] = str(plist[0].get("display_name", ""))
			plist[0]["ready"] = true
	for dr in dead:
		_local_rooms.erase(dr)

func leave_room() -> void:
	disconnect_ws()
	if not is_in_room():
		return
	var rid := get_room_id()
	current_room = {}
	_last_poll_status = ""
	_match_hb_timer = 0.0
	_sync_web_unload_leave()
	if MarketService.server_mode != "local_node":
		await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/leave", {"room_id": rid}, _can_probe_http())
	else:
		_remove_local_user(MarketService.get_username())
	emit_signal("room_changed", {})

func start_room_match() -> Dictionary:
	if not is_in_room():
		return {"ok": false, "error": "Você não está em uma sala."}
	if not is_host():
		return {"ok": false, "error": "Apenas o anfitrião pode iniciar a partida."}
	var resp: Dictionary = await MarketService._http_request(HTTPClient.METHOD_POST, "/api/rooms/start", {"room_id": get_room_id()}, _can_probe_http())
	if not bool(resp.get("_offline", false)):
		if bool(resp.get("ok", false)):
			current_room = resp.get("room", current_room)
	current_room["status"] = "playing"
	_last_poll_status = "playing"
	send_ws({"op": "start_match", "user": MarketService.get_username(), "map_id": str(current_room.get("map_id", "hospital"))})
	emit_signal("room_changed", current_room)
	return {"ok": true, "room": current_room}
