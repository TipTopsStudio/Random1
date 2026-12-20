extends RefCounted

const LIMIT := 16
static var path := "user://player.cfg"
static var saved_name := ""
static var account_id := ""

static func valid(value: String) -> bool:
	if value.is_empty() or value.length() > LIMIT or value != value.strip_edges():
		return false
	for ch in value:
		if not ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 _-.":
			return false
	return true

static func get_account_id() -> String:
	if not account_id.is_empty():
		return account_id
	read()
	return account_id

static func _generate_pc_id() -> String:
	var raw := OS.get_unique_id().strip_edges()
	if not raw.is_empty():
		return raw.sha256_text().substr(0, 12)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "%06x%06x" % [rng.randi() & 0xffffff, rng.randi() & 0xffffff]

static func read() -> void:
	var cfg := ConfigFile.new()
	saved_name = ""
	var loaded := (cfg.load(path) == OK)
	if loaded:
		var value = cfg.get_value("profile","name","")
		if value is String and valid(value):
			saved_name = value
		var aid = cfg.get_value("profile","id","")
		if aid is String and aid.length() >= 8 and aid.length() <= 24:
			account_id = aid
	if account_id.is_empty():
		account_id = _generate_pc_id()
		cfg.set_value("profile","id",account_id)
		if not saved_name.is_empty():
			cfg.set_value("profile","name",saved_name)
		cfg.save(path)

static func display() -> String:
	return saved_name if not saved_name.is_empty() else "You"

static func save(value: String) -> bool:
	if not valid(value):
		return false
	if account_id.is_empty():
		read()
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("profile","id",account_id)
	cfg.set_value("profile","name",value)
	if cfg.save(path) != OK:
		return false
	saved_name = value
	return true
