extends SceneTree

## Headless unit test runner for Oracle Pool.
## Usage: godot --headless --path . --script tests/test_runner.gd

const TEST_SUITES: Array[String] = [
	"res://tests/unit/test_physics_determinism.gd",
	"res://tests/unit/test_spin_curves.gd",
	"res://tests/unit/test_trajectory_predictor.gd",
	"res://tests/unit/test_hud_and_upgrades.gd",
	"res://tests/unit/test_rules_8ball.gd",
	"res://tests/unit/test_audio_and_polish.gd",
	"res://tests/unit/test_progression_and_skills.gd",
	"res://tests/unit/test_themes_and_juice.gd",
	"res://tests/unit/test_stats_and_achievements.gd",
]


var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run_all()
	return false


func _run_all() -> void:
	var total_suites: int = TEST_SUITES.size()
	var failed_suites: int = 0
	var total_failures: int = 0

	print("=== Oracle Pool Headless Test Runner ===")
	for suite_path in TEST_SUITES:
		var script: GDScript = load(suite_path)
		if script == null:
			printerr("[ERROR] Failed to load test suite: %s" % suite_path)
			failed_suites += 1
			total_failures += 1
			continue

		var suite = script.new()
		var failures: Array[String] = suite.run()
		if failures.is_empty():
			print("[PASS] %s" % suite_path)
		else:
			failed_suites += 1
			total_failures += failures.size()
			printerr("[FAIL] %s (%d failure(s)):" % [suite_path, failures.size()])
			for msg in failures:
				printerr("  - %s" % msg)

	print("=== Summary: %d/%d suites passed ===" % [total_suites - failed_suites, total_suites])
	quit(0 if total_failures == 0 else 1)
