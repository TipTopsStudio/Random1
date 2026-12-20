extends SceneTree
# The account server: names, passwords, sessions, recovery, saves, conflicts, and that nothing secret is on the disk.
const Accounts = preload("res://sunset/accounts.gd")
const HOME := "user://test_accounts"
const KEY := "aa11"
var a

func _initialize():
	for file in DirAccess.get_files_at(HOME): DirAccess.remove_absolute(HOME.path_join(file))
	a = Accounts.new(HOME)
	var key := KEY.repeat(16)
	var other := "bb22".repeat(16)
	for bad in ["ab", "name with space", "../../evil", "a/b", "x".repeat(17), 5, null]:
		assert(ask({"op": "register", "name": bad, "key": key}).error == "bad")
	for text in ["", "[]", "nonsense", "{}", '{"op":5}', '{"op":"load","token":7}']: assert(a.handle(text, 0).has("error"))
	var made := ask({"op": "register", "name": "Mason", "key": key, "id": "0123456789ab"})
	assert(made.ok and made.id == "0123456789ab" and made.token.length() == 64 and made.code.length() == 19)
	assert(ask({"op": "register", "name": "mASON", "key": other}).error == "taken")
	var second := ask({"op": "register", "name": "Woods", "key": other, "id": "0123456789ab"})
	assert(second.ok and second.id != made.id)
	var disk := ""
	for file in DirAccess.get_files_at(HOME): disk += FileAccess.get_file_as_string(HOME.path_join(file))
	for secret in [key, other, made.token, made.code, made.code.replace("-", "")]: assert(not disk.contains(secret))
	assert(ask({"op": "register", "name": "nul", "key": key}).ok and ask({"op": "login", "name": "nul", "key": key}).ok)
	print("PASS names and what is stored")
	# Saves and two computers
	assert(ask({"op": "load", "token": made.token, "rev": -1}).save == "")
	assert(ask({"op": "store", "token": made.token, "base": 0, "save": "one"}).rev == 1)
	assert(not ask({"op": "load", "token": made.token, "rev": 1}).has("save"))
	var clash := ask({"op": "store", "token": made.token, "base": 0, "save": "two"})
	assert(clash.error == "conflict" and clash.save == "one" and clash.rev == 1)
	assert(ask({"op": "store", "token": made.token, "base": 1, "save": "x".repeat(Accounts.MAX_SAVE + 1)}).error == "bad")
	assert(ask({"op": "load", "token": second.token, "rev": -1}).save == "", "accounts must not see each other")
	a = Accounts.new(HOME) # the server starts again
	assert(ask({"op": "load", "token": made.token, "rev": 0}).save == "one")
	print("PASS saves")
	var again := ask({"op": "login", "name": "MASON", "key": key})
	assert(again.ok and again.name == "Mason" and again.rev == 1)
	assert(ask({"op": "logout", "token": again.token}).ok and ask({"op": "load", "token": again.token}).error == "session")
	for i in 5: assert(ask({"op": "login", "name": "Mason", "key": other}, 1000).error == "login")
	assert(ask({"op": "login", "name": "Mason", "key": key}, 1000).seconds == 30)
	assert(ask({"op": "load", "token": made.token, "rev": 1}, 1000).ok, "a blocked name must not throw out its owner")
	assert(ask({"op": "login", "name": "Mason", "key": key}, 40000).ok)
	assert(ask({"op": "login", "name": "Nobody", "key": key}, 1000).error == "login")
	print("PASS signing in")
	assert(ask({"op": "reset", "name": "Mason", "code": "AAAA-BBBB-CCCC-DDDD", "key": other}).error == "code")
	var fresh := ask({"op": "reset", "name": "Mason", "code": made.code.to_lower(), "key": other})
	assert(fresh.ok and fresh.code != made.code)
	assert(ask({"op": "load", "token": made.token}).error == "session")
	assert(ask({"op": "login", "name": "Mason", "key": key}).error == "login" and ask({"op": "login", "name": "Mason", "key": other}).ok)
	assert(ask({"op": "reset", "name": "Mason", "code": made.code, "key": key}).error == "code")
	for i in 10: ask({"op": "login", "name": "Mason", "key": other})
	assert(a._read("mason").sessions.size() == Accounts.MAX_SESSIONS)
	for i in 30: ask({"op": "register", "name": "many%d" % i, "key": key}, 5000)
	assert(a.ids.size() <= 3 + Accounts.NEW_PER_WINDOW)
	print("PASS recovery and limits")
	print("PASS ACCOUNTS")
	quit()

func ask(what: Dictionary, now := 0) -> Dictionary:
	return a.handle(JSON.stringify(what), now)
