extends RefCounted
# The accounts of the launcher, kept by the matchmaking server. One request per message: "ACCOUNT " and a JSON object.
# The password itself never gets here. The launcher stretches it into a key (PBKDF2, 600000 rounds) and only a salted hash of
# that key is stored. Sessions and recovery codes are random and stored as hashes too.
const MAX_PACKET := 120000
const MAX_SAVE := 100000
const MAX_ACCOUNTS := 5000
const MAX_SESSIONS := 8
const NEW_PER_WINDOW := 20
const WINDOW := 600000
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789" # without the ones that look alike

var folder := "user://accounts"
var crypto := Crypto.new()
var sessions := {} # token hash -> lower case name
var ids := {} # account id -> lower case name
var wrong := {} # lower case name -> [tries in a row, no more before]
var made: Array[int] = []


func _init(where := "") -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--accounts="): folder = arg.get_slice("=", 1)
	if not where.is_empty(): folder = where
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"): continue
		var key := file.get_basename().trim_prefix("user_")
		var who := _read(key)
		if who.is_empty(): continue
		ids[who.id] = key
		for session in who.sessions: sessions[session[0]] = key


static func valid_name(value) -> bool:
	if not value is String or value.length() < 3 or value.length() > 16: return false
	for letter in value:
		if not letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-": return false
	return true


static func _hex(value, length: int) -> bool:
	return value is String and value.length() == length and value.is_valid_hex_number()


func handle(text: String, now: int) -> Dictionary:
	var ask = JSON.parse_string(text)
	if not ask is Dictionary: return {"error": "bad"}
	match ask.get("op"):
		"hello": return {"ok": true}
		"register": return _register(ask, now)
		"login": return _login(ask, now)
		"reset": return _reset(ask, now)
		"load", "store", "logout":
			if not _hex(ask.get("token"), 64): return {"error": "session"}
			var token: String = ask.token.sha256_text()
			var who := _read(sessions.get(token, ""))
			if who.is_empty(): return {"error": "session"}
			return call("_" + ask.op, ask, who, token)
	return {"error": "bad"}


func _register(ask: Dictionary, now: int) -> Dictionary:
	if not valid_name(ask.get("name")) or not _hex(ask.get("key"), 64): return {"error": "bad"}
	if FileAccess.file_exists(_file(ask.name.to_lower())): return {"error": "taken"}
	made = made.filter(func(at): return now - at < WINDOW)
	if made.size() >= NEW_PER_WINDOW or ids.size() >= MAX_ACCOUNTS: return {"error": "busy"}
	# The id of the save on that computer, so that friends keep finding its owner. Nobody gets the id of another account.
	var id = ask.get("id", "")
	if not _hex(id, 12) or ids.has(id): id = crypto.generate_random_bytes(6).hex_encode()
	var who := {"name": ask.name, "id": id, "sessions": [], "rev": 0, "save": "", "since": int(Time.get_unix_time_from_system())}
	_set_key(who, ask.key)
	var code := _new_code(who)
	var token := _new_session(who)
	if not _write(who): return {"error": "disk"}
	made.append(now)
	ids[id] = who.name.to_lower()
	return {"ok": true, "name": who.name, "id": id, "token": token, "code": code, "rev": 0}


func _login(ask: Dictionary, now: int) -> Dictionary:
	if not valid_name(ask.get("name")) or not _hex(ask.get("key"), 64): return {"error": "login"}
	var left := _blocked(ask.name.to_lower(), now)
	if left > 0: return {"error": "wait", "seconds": left}
	var who := _read(ask.name.to_lower())
	if who.is_empty() or not _same(who.key, _mix(who.salt, ask.key)):
		_count_wrong(ask.name.to_lower(), now)
		return {"error": "login"}
	wrong.erase(ask.name.to_lower())
	var token := _new_session(who)
	if not _write(who): return {"error": "disk"}
	return {"ok": true, "name": who.name, "id": who.id, "token": token, "rev": int(who.rev)}


# A forgotten password: the recovery code sets a new one, signs everybody else out and is used up.
func _reset(ask: Dictionary, now: int) -> Dictionary:
	if not valid_name(ask.get("name")) or not _hex(ask.get("key"), 64) or not ask.get("code") is String: return {"error": "code"}
	var left := _blocked(ask.name.to_lower(), now)
	if left > 0: return {"error": "wait", "seconds": left}
	var who := _read(ask.name.to_lower())
	if who.is_empty() or not _same(who.code, _mix(who.salt, _plain(ask.code))):
		_count_wrong(ask.name.to_lower(), now)
		return {"error": "code"}
	wrong.erase(ask.name.to_lower())
	for session in who.sessions: sessions.erase(session[0])
	who.sessions = []
	_set_key(who, ask.key)
	var code := _new_code(who)
	var token := _new_session(who)
	if not _write(who): return {"error": "disk"}
	return {"ok": true, "name": who.name, "id": who.id, "token": token, "code": code, "rev": int(who.rev)}


func _load(ask: Dictionary, who: Dictionary, _token: String) -> Dictionary:
	var reply := {"ok": true, "name": who.name, "id": who.id, "rev": int(who.rev)}
	if int(ask.get("rev", -1)) != int(who.rev): reply.save = who.save
	return reply


# "base" is the revision the sender last saw. Somebody who played elsewhere in between has to choose which save stays.
func _store(ask: Dictionary, who: Dictionary, _token: String) -> Dictionary:
	var save = ask.get("save")
	if not save is String or save.is_empty() or save.length() > MAX_SAVE: return {"error": "bad"}
	if int(ask.get("base", -1)) != int(who.rev): return {"error": "conflict", "rev": int(who.rev), "save": who.save}
	who.rev = int(who.rev) + 1
	who.save = save
	if not _write(who): return {"error": "disk"}
	return {"ok": true, "rev": who.rev}


func _logout(_ask: Dictionary, who: Dictionary, token: String) -> Dictionary:
	who.sessions = who.sessions.filter(func(session): return session[0] != token)
	if not _write(who): return {"error": "disk"}
	sessions.erase(token)
	return {"ok": true}


func _set_key(who: Dictionary, key: String) -> void:
	who.salt = crypto.generate_random_bytes(16).hex_encode()
	who.key = _mix(who.salt, key)


func _new_code(who: Dictionary) -> String:
	var code := ""
	for byte in crypto.generate_random_bytes(64):
		if byte < 248 and code.length() < 16: code += LETTERS[byte % LETTERS.length()]
	who.code = _mix(who.salt, code)
	return "-".join([code.substr(0, 4), code.substr(4, 4), code.substr(8, 4), code.substr(12, 4)])


func _new_session(who: Dictionary) -> String:
	var token := crypto.generate_random_bytes(32).hex_encode()
	who.sessions.append([token.sha256_text(), int(Time.get_unix_time_from_system())])
	while who.sessions.size() > MAX_SESSIONS: sessions.erase(who.sessions.pop_front()[0])
	sessions[token.sha256_text()] = who.name.to_lower()
	return token


static func _plain(code: String) -> String:
	return code.to_upper().replace("-", "").replace(" ", "")


static func _mix(salt: String, secret: String) -> String:
	return (salt + ":" + secret.to_lower()).sha256_text()


func _same(a: String, b: String) -> bool:
	return crypto.constant_time_compare(a.to_ascii_buffer(), b.to_ascii_buffer())


func _blocked(key: String, now: int) -> int:
	return maxi(0, ceili((wrong.get(key, [0, 0])[1] - now) / 1000.0))


# Five tries, then a pause that doubles up to a quarter of an hour.
func _count_wrong(key: String, now: int) -> void:
	if wrong.size() > 10000: wrong.clear()
	var tries: int = wrong.get(key, [0, 0])[0] + 1
	wrong[key] = [tries, now + mini(900000, 30000 << mini(tries - 5, 5)) if tries >= 5 else 0]


func _file(key: String) -> String:
	return folder.path_join("user_" + key + ".json") # Windows has no files called con or nul


func _read(key: String) -> Dictionary:
	if key.is_empty(): return {}
	for path in [_file(key), _file(key) + ".bak"]:
		if not FileAccess.file_exists(path): continue
		var who = JSON.parse_string(FileAccess.get_file_as_string(path))
		if who is Dictionary and who.has_all(["name", "id", "sessions", "rev", "save", "salt", "key", "code"]): return who
	return {}


func _write(who: Dictionary) -> bool:
	var path := _file(who.name.to_lower())
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(who))
	file.close()
	if file.get_error() != OK: return false
	if FileAccess.file_exists(path): DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".new", path) == OK
