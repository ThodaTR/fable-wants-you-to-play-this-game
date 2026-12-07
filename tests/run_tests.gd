extends SceneTree
## Test runner. Usage: godot --headless --path . --script res://tests/run_tests.gd

const SUITES: Array[String] = [
	"res://tests/test_turkish.gd",
	"res://tests/test_word_filter.gd",
	"res://tests/test_fold.gd",
	"res://tests/test_thing.gd",
	"res://tests/test_notebook.gd",
	"res://tests/test_player_state.gd",
	"res://tests/test_data.gd",
	"res://tests/test_round.gd",
	"res://tests/test_writing_line.gd",
	"res://tests/test_ending.gd",
	"res://tests/test_lang.gd",
	"res://tests/test_sound.gd",
]

var passed: int = 0
var failed: int = 0
var current: String = ""

func eq(label: String, expected: Variant, actual: Variant) -> void:
	if typeof(expected) == typeof(actual) and expected == actual:
		passed += 1
	else:
		failed += 1
		print("FAIL [%s] %s: expected=%s actual=%s" % [current, label, var_to_str(expected), var_to_str(actual)])

func ok(label: String, cond: bool) -> void:
	eq(label, true, cond)

func _initialize() -> void:
	await process_frame # the root must be inside the tree before suites build nodes (test_sound)
	DirAccess.make_dir_recursive_absolute("user://test-tmp")
	for path in SUITES:
		current = path.get_file()
		var scr: Script = load(path)
		if scr == null:
			failed += 1
			print("FAIL [%s] could not load suite" % current)
			continue
		var inst: Object = scr.new()
		await inst.run(self)
	_rm_rf(ProjectSettings.globalize_path("user://test-tmp"))
	print("PASS %d / FAIL %d" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _rm_rf(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm_rf(dir.path_join(d))
	DirAccess.remove_absolute(dir)
