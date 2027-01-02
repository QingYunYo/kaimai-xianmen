extends SceneTree
## 无界面回归入口（隔离存档；不会写入 _local_saves）：
##   godot --headless --path . --script res://tests/run_tests.gd

const TestSim := preload("res://tests/test_sim.gd")
const TestI18n := preload("res://tests/test_i18n.gd")
const TestArt := preload("res://tests/test_art.gd")
const TestSave := preload("res://tests/test_save.gd")
const TestUI := preload("res://tests/test_ui.gd")
const TestWendao := preload("res://tests/test_wendao.gd")
const TestWendaoUI := preload("res://tests/test_wendao_ui.gd")
const TestWuxing := preload("res://tests/test_wuxing.gd")
const TestWuxingUI := preload("res://tests/test_wuxing_ui.gd")
const TestFirstBatch := preload("res://tests/test_first_batch.gd")
const TestStorageAccess := preload("res://tests/test_storage_access.gd")
const TestBrandIcon := preload("res://tests/test_brand_icon.gd")
const TestCultivationRotation := preload("res://tests/test_cultivation_rotation.gd")
const TestRotationUI := preload("res://tests/test_rotation_ui.gd")
const TestCasketLedger := preload("res://tests/test_casket_ledger.gd")
const TestCalendar := preload("res://tests/test_calendar.gd")
const TestWendaoAuto := preload("res://tests/test_wendao_auto.gd")
const TestRealmFog := preload("res://tests/test_realm_fog.gd")
const TestTransplant := preload("res://tests/test_transplant.gd")
const TestTransplantUI := preload("res://tests/test_transplant_ui.gd")
const TestSpring := preload("res://tests/test_spring.gd")
const TestSpringUI := preload("res://tests/test_spring_ui.gd")
const TestBeltFlow := preload("res://tests/test_belt_flow.gd")
const TestBeltRoute := preload("res://tests/test_belt_route.gd")
const TestBeltUI := preload("res://tests/test_belt_ui.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== 开脉仙门自动化测试 ===")
	var suites: Array = []
	suites.append(TestSim.new())
	suites.append(TestI18n.new())
	suites.append(TestArt.new())
	suites.append(TestSave.new())
	suites.append(TestUI.new())
	suites.append(TestWendao.new())
	suites.append(TestWendaoUI.new())
	suites.append(TestWuxing.new())
	suites.append(TestWuxingUI.new())
	suites.append(TestFirstBatch.new())
	suites.append(TestStorageAccess.new())
	suites.append(TestBrandIcon.new())
	suites.append(TestCultivationRotation.new())
	suites.append(TestRotationUI.new())
	suites.append(TestCasketLedger.new())
	suites.append(TestCalendar.new())
	suites.append(TestWendaoAuto.new())
	suites.append(TestRealmFog.new())
	suites.append(TestTransplant.new())
	suites.append(TestTransplantUI.new())
	suites.append(TestSpring.new())
	suites.append(TestSpringUI.new())
	suites.append(TestBeltFlow.new())
	suites.append(TestBeltRoute.new())
	suites.append(TestBeltUI.new())
	var failed: int = 0
	var total_passed: int = 0
	var selected: PackedStringArray = OS.get_environment("KAISHAN_TEST_SUITES").split(",", false)
	for suite in suites:
		var suite_name: String = str(suite.get_script().resource_path).get_file().get_basename().trim_prefix("test_")
		if not selected.is_empty() and not selected.has(suite_name):
			continue
		var suite_failed: int = await suite.run_all(self)
		failed += suite_failed
		total_passed += suite.passed
		print("SUITE %s: %d passed, %d failed" % [str(suite.get_script().resource_path).get_file(), suite.passed, suite_failed])
	if failed > 0:
		print("TESTS FAILED: %d failed, %d passed" % [failed, total_passed])
		quit(1)
	else:
		print("ALL TESTS PASSED: %d checks" % total_passed)
		quit(0)
