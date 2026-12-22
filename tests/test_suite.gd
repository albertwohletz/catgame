extends RefCounted
class_name TestSuite

var tree: SceneTree
var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var current_test: String = ""
var _current_test_failed: bool = false

func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree

func get_suite_name() -> String:
	return "UnnamedSuite"

func get_tests() -> Array[String]:
	return []

func run() -> Dictionary:
	passed = 0
	failed = 0
	failures.clear()
	print("\n=== %s ===" % get_suite_name())
	for test_name in get_tests():
		current_test = test_name
		_current_test_failed = false
		await call(test_name)
		if _current_test_failed:
			failed += 1
			print("  [FAIL] %s" % test_name)
		else:
			passed += 1
			print("  [PASS] %s" % test_name)
	return {"passed": passed, "failed": failed, "failures": failures.duplicate()}

func _record_failure(message: String) -> void:
	_current_test_failed = true
	var full_msg = "%s::%s: %s" % [get_suite_name(), current_test, message]
	failures.append(full_msg)
	printerr("    ASSERTION FAILED: %s" % full_msg)

func assert_true(cond: bool, message: String = "Expected true") -> void:
	if not cond:
		_record_failure(message)

func assert_false(cond: bool, message: String = "Expected false") -> void:
	if cond:
		_record_failure(message)

func assert_eq(actual, expected, message: String = "") -> void:
	if actual != expected:
		var prefix = (message + " - ") if message != "" else ""
		_record_failure("%sexpected <%s> (%s) but got <%s> (%s)" % [
			prefix, str(expected), type_string(typeof(expected)), str(actual), type_string(typeof(actual))
		])

func assert_ne(actual, not_expected, message: String = "") -> void:
	if actual == not_expected:
		var prefix = (message + " - ") if message != "" else ""
		_record_failure("%sexpected value not equal to <%s>" % [prefix, str(not_expected)])

func assert_null(val, message: String = "") -> void:
	if val != null:
		var prefix = (message + " - ") if message != "" else ""
		_record_failure("%sexpected null but got <%s>" % [prefix, str(val)])

func assert_not_null(val, message: String = "") -> void:
	if val == null:
		var prefix = (message + " - ") if message != "" else ""
		_record_failure("%sexpected non-null value" % prefix)

func assert_contains(haystack: String, needle: String, message: String = "") -> void:
	if not haystack.contains(needle):
		var prefix = (message + " - ") if message != "" else ""
		_record_failure("%sexpected <%s> to contain <%s>" % [prefix, haystack, needle])

func wait_frames(count: int = 1) -> void:
	for i in range(count):
		await tree.process_frame

func free_node(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent():
			node.get_parent().remove_child(node)
		node.queue_free()
	await wait_frames(2)

func load_cat_copy(cat_key: String) -> Cat:
	var res: Cat = ResourceLoader.load("res://cats/%s.tres" % cat_key)
	assert_not_null(res, "Failed to load cat resource: %s" % cat_key)
	return res.duplicate() if res != null else null
