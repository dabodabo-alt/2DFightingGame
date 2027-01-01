extends RefCounted
## Online room match over UDP: room codes, the connection, and the rollback match.
##
## The host makes a room and gets a room code (its internet address, see make_code). The joiner types it.
## The same code also works inside one network: the host sends a "beacon" with the code's hash to the whole
## network (broadcast, DISC_PORT) twice a second, and a joiner that hears the beacon of its code connects to
## that PC directly (many routers can't loop back to their own internet address).
## Messages are var_to_bytes dictionaries ("t" = type). The lobby / select / end messages describe the
## sender's current state and are simply sent again every few frames, so a lost packet does no harm.
##
## Rollback match: each side sends its 10-bit input (main.pack_input) for frame f + DELAY, together with
## the last INPUT_RESEND frames (a lost packet is covered by the next one). The other side's input is
## guessed (its last known one) until it arrives; when it differs from the guess, the match goes back to
## that frame (main.load_state) and plays the frames up to now again. Every CHECK_EVERY frames both sides
## compare a checksum of a frame whose inputs are final, to catch a desync.

const DISC_PORT := 47700
const GAME_PORT := 47701
const PROTO := 3
const DELAY := 2            # local input delay (frames)
const MAX_AHEAD := 8        # how far the match may run on guessed input before it waits
const INPUT_RESEND := 12    # inputs sent in every packet (frames)
const CHECK_EVERY := 120
const TIMEOUT_MS := 3000
const BEACON_WAIT := 60     # frames to listen for the room on this network before trying the code's address

var sock: PacketPeerUDP = null   # game messages
var disc: PacketPeerUDP = null   # beacons (host sends, joiner listens)
var role := ""                   # "", "host", "join"
var connected := false
var peer_ip := ""
var peer_port := 0
var room_code := ""              # host: the code of my room ("" until it is known)
var _want := 0                   # joiner: hash of the code we look for
var _join_t := 0                 # joiner: frames since join_code()
var _found := false              # joiner: the room was heard on this network
var inbox: Array = []            # lobby / select / end messages for main, oldest first
var last_recv_ms := 0
var ping_ms := 0
var _ts_in := 0                  # newest "ts" from the peer, echoed back for the round trip time

# test helpers: hold outgoing packets for lag_frames and drop some of them
var lag_frames := 0
var drop_rate := 0.0
var _outq: Array = []
var _tick := 0
var _rng := RandomNumberGenerator.new()

# ---- the rollback match
var side := 0                 # 0 = player 1 (host), 1 = player 2 (joiner)
var in_match := false
var cur := 0                  # next game frame to play
var local_bits := {}          # frame -> my input
var remote_bits := {}         # frame -> the peer's input (received)
var remote_max := -1          # every frame up to this one has the peer's input
var used := {}                # frame -> the peer input the frame was played with (guess or real)
var states := {}              # frame -> main.save_state() taken just before that frame
var remote_cur := 0           # the peer's cur (as last reported)
var their_adv := 0
var rollbacks := 0
var rolled_frames := 0
var max_roll := 0
var waits := 0
var my_checks := {}           # frame -> checksum
var checked := {}             # frames whose checksum was already sent
var peer_checks := {}
var checks_ok := 0
var desync_at := -1


func _init() -> void:
	_rng.randomize()


# ------------------------------------------------------------------ connection

func host() -> bool:
	close()
	sock = PacketPeerUDP.new()
	if sock.bind(GAME_PORT) != OK:
		sock = null
		return false
	disc = PacketPeerUDP.new()
	disc.set_broadcast_enabled(true)
	disc.set_dest_address("255.255.255.255", DISC_PORT)
	role = "host"
	side = 0
	return true


## Look for the room with this code (poll keeps asking until it answers). False: not a valid code.
func join_code(text: String) -> bool:
	var c := parse_code(text)
	if c.is_empty():
		return false
	close()
	sock = PacketPeerUDP.new()
	if sock.bind(0) != OK:
		sock = null
		return false
	disc = PacketPeerUDP.new()
	disc.bind(DISC_PORT)   # when this fails only the code's own address is tried
	_want = make_code(str(c["ip"]), int(c["port"])).hash()
	_join_t = 0
	_found = false
	role = "join"
	side = 1
	_set_peer(str(c["ip"]), int(c["port"]))
	return true


func _set_peer(ip: String, port: int) -> void:
	peer_ip = ip
	peer_port = port
	sock.set_dest_address(ip, port)


func close() -> void:
	close_port()
	if connected:
		for i in 3:
			send({"t": "bye"})
		_flush(true)
	if sock != null:
		sock.close()
	if disc != null:
		disc.close()
	sock = null
	disc = null
	role = ""
	room_code = ""
	peer_ip = ""
	connected = false
	in_match = false
	inbox.clear()
	_outq.clear()


static func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


func send(d: Dictionary) -> void:
	if sock == null or peer_ip == "":
		return
	d["ts"] = Time.get_ticks_msec()
	d["ets"] = _ts_in
	_outq.append({"at": _tick + lag_frames, "b": var_to_bytes(d)})
	_flush(lag_frames == 0)


func _flush(all: bool) -> void:
	var keep := []
	for q in _outq:
		if all or int(q["at"]) <= _tick:
			if drop_rate <= 0.0 or _rng.randf() >= drop_rate:
				sock.put_packet(q["b"])
		else:
			keep.append(q)
	_outq = keep


## Call once per real frame: beacons, incoming packets, the connection timeout.
## Returns "" or an event for main: "joined" (a player came / we got in), "lost", "bye".
func poll() -> String:
	_tick += 1
	var ev := ""
	if role == "host" and not connected and disc != null and room_code != "" and _tick % 30 == 0:
		disc.put_packet(var_to_bytes({"t": "room", "p": PROTO, "h": room_code.hash()}))
	if role == "join" and not connected and sock != null:
		_join_t += 1
		while disc.get_available_packet_count() > 0:
			var d = bytes_to_var(disc.get_packet())
			var ip := disc.get_packet_ip()
			if d is Dictionary and str(d.get("t", "")) == "room" and int(d.get("p", 0)) == PROTO \
					and int(d.get("h", 0)) == _want and not _found:
				_found = true
				_set_peer(ip, GAME_PORT)
		if (_found or _join_t > BEACON_WAIT) and _tick % 15 == 0:
			send({"t": "hello", "p": PROTO})
	if sock == null:
		return ev
	_flush(false)
	while sock.get_available_packet_count() > 0:
		var raw := sock.get_packet()
		var ip := sock.get_packet_ip()
		var port := sock.get_packet_port()
		var d = bytes_to_var(raw)
		if not (d is Dictionary):
			continue
		var t := str(d.get("t", ""))
		if role == "host" and t == "hello":
			if int(d.get("p", 0)) != PROTO:
				continue
			if not connected:
				_set_peer(ip, port)
				connected = true
				ev = "joined"
			if ip == peer_ip and port == peer_port:
				send({"t": "welcome"})
		if connected and (ip != peer_ip or port != peer_port):
			continue
		last_recv_ms = Time.get_ticks_msec()
		_ts_in = int(d.get("ts", 0))
		if int(d.get("ets", 0)) > 0:
			ping_ms = Time.get_ticks_msec() - int(d["ets"])
		match t:
			"welcome":
				if role == "join" and not connected:
					_set_peer(ip, port)   # answer to whoever let us in
					connected = true
					ev = "joined"
			"in":
				_take_inputs(d)
			"chk":
				peer_checks[int(d["f"])] = int(d["h"])
				_compare_checks()
			"bye":
				connected = false
				in_match = false
				return "bye"
			"hello":
				pass
			_:
				inbox.append(d)
	if connected and Time.get_ticks_msec() - last_recv_ms > TIMEOUT_MS:
		connected = false
		in_match = false
		return "lost"
	return ev


# ------------------------------------------------------------------ rollback match

func begin_match() -> void:
	in_match = true
	cur = 0
	local_bits = {}
	remote_bits = {}
	used = {}
	states = {}
	for f in DELAY:
		local_bits[f] = 0
		remote_bits[f] = 0
	remote_max = DELAY - 1
	remote_cur = 0
	their_adv = 0
	rollbacks = 0
	rolled_frames = 0
	max_roll = 0
	waits = 0
	my_checks = {}
	checked = {}
	peer_checks = {}
	checks_ok = 0
	desync_at = -1


func _take_inputs(d: Dictionary) -> void:
	if not in_match or int(d.get("m", -1)) != match_id:
		return
	remote_cur = int(d.get("cur", remote_cur))
	their_adv = int(d.get("adv", 0))
	var s := int(d["s"])
	var b: PackedInt32Array = d["b"]
	for i in b.size():
		var f := s + i
		if f <= remote_max or remote_bits.has(f):
			continue
		remote_bits[f] = b[i]
	while remote_bits.has(remote_max + 1):
		remote_max += 1


var match_id := 0   # set by main for every match: inputs of an older match are ignored


## The peer's input for frame f: the real one if it arrived, otherwise the guess (its last known input).
func _peer(f: int) -> int:
	if remote_bits.has(f):
		return remote_bits[f]
	if f < 0:
		return 0
	return remote_bits.get(remote_max, 0)


func _mine(f: int) -> int:
	return int(local_bits.get(f, 0)) if f >= 0 else 0


## One real frame of the match. `bits` = my input now (main.in_bits). main.net_play(f, b0, p0, b1, p1)
## plays game frame f with both sides' input (this frame's and the previous frame's bits).
func tick(main, bits: int) -> void:
	if not local_bits.has(cur + DELAY):
		local_bits[cur + DELAY] = bits
	# send my newest inputs (with the last few again in case one got lost)
	var top := cur + DELAY
	var s := maxi(0, top - INPUT_RESEND + 1)
	var arr := PackedInt32Array()
	for f in range(s, top + 1):
		arr.append(_mine(f))
	send({"t": "in", "m": match_id, "s": s, "b": arr, "cur": cur, "adv": cur - remote_cur})
	# the peer's real input differs from what a played frame guessed: go back and play again
	var back := -1
	for f in range(maxi(0, cur - MAX_AHEAD - 2), cur):
		if used.has(f) and remote_bits.has(f) and int(used[f]) != int(remote_bits[f]):
			back = f
			break
	if back >= 0 and states.has(back):
		main.load_state(states[back])
		rollbacks += 1
		rolled_frames += cur - back
		max_roll = maxi(max_roll, cur - back)
		for f in range(back, cur):
			if f > back:
				states[f] = main.save_state()
			_play(main, f)
	# go on, unless too far ahead of the peer's input, or ahead of the peer's clock
	var wait := cur - remote_max > MAX_AHEAD
	var adv := cur - remote_cur
	if not wait and _tick % 8 == 0 and (adv - their_adv) / 2.0 >= 1.0:
		wait = true   # let the slower side catch up (both sides then run about the same frame)
	if wait:
		waits += 1
	else:
		states[cur] = main.save_state()
		_play(main, cur)
		cur += 1
	_checks(main)
	# forget what can no longer be needed
	var old := mini(remote_max, cur) - MAX_AHEAD - 4
	for k in states.keys():
		if int(k) < old:
			states.erase(k)
	for dict in [used, local_bits, remote_bits]:
		for k in dict.keys():
			if int(k) < old - INPUT_RESEND - 2:
				dict.erase(k)


func _play(main, f: int) -> void:
	used[f] = _peer(f)
	var b := [_mine(f), _peer(f)] if side == 0 else [_peer(f), _mine(f)]
	var p := [_mine(f - 1), _peer(f - 1)] if side == 0 else [_peer(f - 1), _mine(f - 1)]
	main.net_play(b[0], p[0], b[1], p[1])


## Frame k's state (taken just before frame k) is final once every input before k is real.
func _checks(main) -> void:
	var k := (mini(remote_max + 1, cur - 1) / CHECK_EVERY) * CHECK_EVERY
	if k <= 0 or checked.has(k) or not states.has(k):
		return
	checked[k] = true
	my_checks[k] = main.state_hash(states[k])
	send({"t": "chk", "f": k, "h": my_checks[k]})
	_compare_checks()


func _compare_checks() -> void:
	for k in my_checks.keys():
		if peer_checks.has(k):
			if int(peer_checks[k]) == int(my_checks[k]):
				checks_ok += 1
			elif desync_at < 0:
				desync_at = int(k)
			my_checks.erase(k)
			peer_checks.erase(k)


# ------------------------------------------------------------------ internet: UPnP and room codes
# The host asks its router (UPnP) to send UDP GAME_PORT from the internet to this PC, and learns its
# internet (external) address from the router. That address and the port become the room code.
# UPnP talks to the router for up to a few seconds, so it runs on a thread; poll_port() picks up the result.

var upnp_state := ""    # "" / "working" / "ok" / "fail"
var upnp_err := ""      # why it failed (a Loc key)
var ext_ip := ""        # the internet address (when upnp_state == "ok")
var _upnp: UPNP = null
var _thread: Thread = null
var _mapped := false


func open_port() -> void:
	if upnp_state == "working":
		return
	upnp_state = "working"
	upnp_err = ""
	ext_ip = ""
	room_code = ""
	_thread = Thread.new()
	_thread.start(_upnp_work)


func _upnp_work() -> void:
	var u := UPNP.new()
	var r := u.discover(2000, 2, "InternetGatewayDevice")
	if r != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		upnp_err = "NO UPNP ROUTER FOUND"
		return
	if u.add_port_mapping(GAME_PORT, GAME_PORT, "SIGRUN FIGHT", "UDP", 0) != UPNP.UPNP_RESULT_SUCCESS:
		upnp_err = "THE ROUTER REFUSED TO OPEN THE PORT"
		return
	_upnp = u
	_mapped = true
	ext_ip = u.query_external_address()
	if ext_ip == "" or ext_ip.count(".") != 3:
		upnp_err = "COULD NOT GET THE INTERNET ADDRESS"
		ext_ip = ""


## Call every frame while waiting: turns "working" into "ok" or "fail" once the thread is done.
func poll_port() -> void:
	if upnp_state != "working" or _thread == null or _thread.is_alive():
		return
	_thread.wait_to_finish()
	_thread = null
	upnp_state = "ok" if upnp_err == "" else "fail"
	if upnp_state == "ok" and is_shared_address(ext_ip):
		upnp_state = "fail"
		upnp_err = "THE ROUTER IS BEHIND ANOTHER ROUTER (SHARED ADDRESS)"
	# no internet address: the code still works for a player on the same network
	var ips := local_ips()
	if upnp_state == "ok":
		room_code = make_code(ext_ip)
	elif not ips.is_empty():
		room_code = make_code(ips[0])


## Closes the port again (when leaving the room or the game).
func close_port() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _mapped and _upnp != null:
		_upnp.delete_port_mapping(GAME_PORT, "UDP")
	_mapped = false
	_upnp = null
	upnp_state = ""


## Addresses that can't be reached from the internet (private, shared by the provider, ...).
static func is_shared_address(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4:
		return true
	var a := int(p[0])
	var b := int(p[1])
	return a == 10 or a == 127 or a == 0 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168) \
		or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)


# Room code: the IPv4 address and port (48 bits) and a 2-bit check, scrambled a little so the address
# isn't readable at a glance, written as 10 letters/digits "XXXXX-XXXXX" (no I, L, O, U).
const CODE_CHARS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const CODE_MASK := 0x5A3C_96E1_7B2D


static func make_code(ip: String, port := GAME_PORT) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return ""
	var v := 0
	for x in p:
		v = (v << 8) | (int(x) & 255)
	v = ((v << 16) | (port & 0xFFFF)) ^ CODE_MASK
	var chk := 0
	for i in 24:
		chk ^= (v >> (i * 2)) & 3
	v = (v << 2) | chk
	var out := ""
	for i in 10:
		out = CODE_CHARS[v & 31] + out
		v >>= 5
	return out.substr(0, 5) + "-" + out.substr(5)


## A room code, or a plain address "1.2.3.4" / "1.2.3.4:47701" -> {"ip", "port"}; {} when it isn't valid.
static func parse_code(text: String) -> Dictionary:
	var t := text.strip_edges().to_upper()
	if t.count(".") == 3:
		var port := GAME_PORT
		if ":" in t:
			port = int(t.get_slice(":", 1))
			t = t.get_slice(":", 0)
		for x in t.split("."):
			if not x.is_valid_int() or int(x) < 0 or int(x) > 255:
				return {}
		if port <= 0 or port > 65535:
			return {}
		return {"ip": t, "port": port}
	t = t.replace("-", "").replace(" ", "").replace("O", "0").replace("I", "1").replace("L", "1")
	if t.length() != 10:
		return {}
	var v := 0
	for ch in t:
		var k := CODE_CHARS.find(ch)
		if k < 0:
			return {}
		v = (v << 5) | k
	var chk := v & 3
	v >>= 2
	var c2 := 0
	for i in 24:
		c2 ^= (v >> (i * 2)) & 3
	if c2 != chk:
		return {}
	v ^= CODE_MASK
	var port2 := v & 0xFFFF
	v >>= 16
	var ip := "%d.%d.%d.%d" % [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]
	return {"ip": ip, "port": port2}
