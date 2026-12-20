extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var directory := args[0] if not args.is_empty() else "res://gsc/custom"
	var output := args[1] if args.size() > 1 else "res://build/scan"
	if not ClassDB.class_exists("T6Runtime"):
		push_error("T6Runtime extension is unavailable")
		quit(1)
		return
	var runtime = ClassDB.instantiate("T6Runtime")
	runtime.load_directory(directory)
	var extra_roots := args.slice(2)
	for root in extra_roots:
		runtime.append_directory(root)
	var compiled: bool = runtime.compile_all()
	var linked: bool = runtime.link_all()
	var report: Dictionary = runtime.report()
	report["directory"] = directory
	report["additional_directories"] = extra_roots
	var md := "# GSC compatibility scan\n\nDirectory: %s\n\nDiscovered %d, compiled %d, linked %d.\n" % [
		directory, report.discovered, report.compiled, report.linked]
	if not extra_roots.is_empty():
		md += "\nAdditional roots: " + ", ".join(extra_roots) + "\n"
	for item: Dictionary in report.diagnostics:
		md += "\n- %s %s:%d %s" % [item.phase, item.path, item.line, item.message]
	if not _write(output + ".json", JSON.stringify(report, "\t") + "\n") or not _write(output + ".md", md + "\n"):
		quit(1)
		return
	print(md)
	quit(0 if compiled and linked else 2)

func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write " + path)
		return false
	file.store_string(contents)
	return file.get_error() == OK
