@tool
extends EditorPlugin

var _dock: VBoxContainer
var _directory: LineEdit
var _script_name: LineEdit
var _function_name: LineEdit
var _search: LineEdit
var _scripts: ItemList
var _diagnostics: ItemList
var _runtime_status: Label
var _compatibility: Label
var _thread_details: TextEdit
var _pause_button: Button
var _budget: SpinBox
var _runtime: Object
var _paused := false

func _enter_tree() -> void:
	if not ClassDB.class_exists("T6Runtime"):
		push_warning("T6 Runtime requires a built Windows x64 GDExtension.")
		return
	_runtime = ClassDB.instantiate("T6Runtime")
	_dock = VBoxContainer.new()
	_dock.name = "T6 Runtime"
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock.add_child(tabs)
	var scripts := _tab(tabs, "Scripts")
	_search = _line(scripts, "Filter script paths")
	_search.text_changed.connect(func(_value: String): _refresh())
	_scripts = ItemList.new()
	_scripts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scripts.add_child(_scripts)
	_scripts.item_selected.connect(_select_script)
	_scripts.item_activated.connect(_open_source)
	_button(scripts, "Scan directory", _scan)

	var compiler := _tab(tabs, "Compiler")
	_button(compiler, "Compile all", func(): _runtime.compile_all(); _refresh())
	_button(compiler, "Link all", func(): _runtime.link_all(); _refresh())
	_diagnostics = ItemList.new()
	_diagnostics.size_flags_vertical = Control.SIZE_EXPAND_FILL
	compiler.add_child(_diagnostics)
	_diagnostics.item_activated.connect(_open_diagnostic)

	var execution := _tab(tabs, "Runtime")
	_script_name = _line(execution, "Script path", "main")
	_function_name = _line(execution, "Function name", "main")
	_button(execution, "Execute", func(): _runtime.execute(_script_name.text, _function_name.text); _refresh())
	_pause_button = _button(execution, "Pause", func(): _set_paused(not _paused))
	_button(execution, "Stop", func(): _runtime.stop(); _refresh())
	_runtime_status = Label.new()
	_runtime_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	execution.add_child(_runtime_status)

	var debugger := _tab(tabs, "Debugger")
	_button(debugger, "Inspect threads", _inspect_threads)
	_button(debugger, "Run one VM instruction", _step_instruction)
	_thread_details = TextEdit.new()
	_thread_details.editable = false
	_thread_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	debugger.add_child(_thread_details)

	var compatibility := _tab(tabs, "Compatibility")
	_compatibility = Label.new()
	compatibility.add_child(_compatibility)

	var settings := _tab(tabs, "Settings")
	_directory = _line(settings, "GSC source directory", "res://gsc/custom")
	var budget_label := Label.new()
	budget_label.text = "Instructions per frame"
	settings.add_child(budget_label)
	_budget = SpinBox.new()
	_budget.min_value = 1
	_budget.max_value = 1000000
	_budget.value = 10000
	settings.add_child(_budget)

	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	_scan()
	set_process(true)

func _exit_tree() -> void:
	set_process(false)
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
	_runtime = null

func _process(delta: float) -> void:
	if _runtime != null and not _paused:
		_runtime.tick(delta, int(_budget.value))
		if _runtime.active_threads() != 0 or not _runtime_status.text.begins_with("Active threads: 0"):
			_refresh_runtime()

func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = title
	tabs.add_child(tab)
	return tab

func _line(parent: Control, placeholder: String, initial := "") -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = placeholder
	line.text = initial
	parent.add_child(line)
	return line

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _scan() -> void:
	_runtime.load_directory(_directory.text)
	_runtime.compile_all()
	_runtime.link_all()
	_refresh()

func _set_paused(paused: bool) -> void:
	_paused = paused
	_pause_button.text = "Resume" if paused else "Pause"

func _refresh() -> void:
	var report: Dictionary = _runtime.report()
	_scripts.clear()
	for path: String in report.scripts:
		if not _search.text.is_empty() and not path.containsn(_search.text):
			continue
		var index := _scripts.add_item(path)
		var entry: Dictionary = report.scripts[path]
		_scripts.set_item_tooltip(index, "Functions: %s\nIncludes: %s" % [
			", ".join(entry.functions), ", ".join(entry.imports)])
	_diagnostics.clear()
	for entry: Dictionary in report.diagnostics:
		var message := "%s:%d %s" % [entry.path, entry.line, entry.message]
		var index := _diagnostics.add_item(message)
		_diagnostics.set_item_metadata(index, entry)
		_diagnostics.set_item_tooltip(index, message)
	_compatibility.text = "Discovered: %d\nCompiled: %d\nLinked: %d\nDiagnostics: %d" % [
		report.discovered, report.compiled, report.linked, report.diagnostics.size()]
	_refresh_runtime()

func _refresh_runtime() -> void:
	var report: Dictionary = _runtime.report()
	var text := "Active threads: %d" % report.active_threads
	if not report.outcomes.is_empty():
		var last: Dictionary = report.outcomes.back()
		text += "\nThread %d %s\nResult: %s" % [last.id, last.state, last.result]
	if not report.diagnostics.is_empty():
		text += "\n" + report.diagnostics.back().message
	_runtime_status.text = text

func _select_script(index: int) -> void:
	_script_name.text = _scripts.get_item_text(index)

func _inspect_threads() -> void:
	var threads: Array = _runtime.inspect_threads()
	_thread_details.text = "No active threads." if threads.is_empty() else JSON.stringify(threads, "\t")

func _step_instruction() -> void:
	_set_paused(true)
	_runtime.tick(0.0, 1)
	_inspect_threads()
	_refresh()

func _open_source(index: int) -> void:
	_show_source(_scripts.get_item_text(index) + ".gsc", 1)

func _open_diagnostic(index: int) -> void:
	var item: Dictionary = _diagnostics.get_item_metadata(index)
	_show_source(item.path + ".gsc", maxi(item.line, 1))

func _show_source(path: String, line: int) -> void:
	var full_path := _directory.text.path_join(path)
	if not FileAccess.file_exists(full_path):
		return
	var dialog := AcceptDialog.new()
	dialog.title = "%s  •  line %d" % [path, line]
	var source := TextEdit.new()
	source.text = FileAccess.get_file_as_string(full_path)
	source.editable = false
	dialog.add_child(source)
	_dock.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(760, 580))
	source.set_caret_line(line - 1)
	source.center_viewport_to_caret()
