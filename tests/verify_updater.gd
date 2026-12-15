extends Node

const UPDATER_SCRIPT_PATH: String = "res://scripts/autoload/Updater.gd"

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		printerr("[FAIL] ", msg)


func _ready() -> void:
	print("--- BEGIN UPDATER VERIFICATION ---")

	var updater_script := load(UPDATER_SCRIPT_PATH) as GDScript
	_check(updater_script != null, "Failed to load Updater.gd")
	if _failed:
		get_tree().quit(1)
		return

	var updater: Node = updater_script.new()
	_check(updater != null, "Failed to instantiate Updater.gd")
	add_child(updater)
	await get_tree().process_frame

	# 1. Configured repository & empty override no-op check
	_check(updater.GITHUB_OWNER == "Aledroc", "GITHUB_OWNER should be set to Aledroc")
	_check(updater.GITHUB_REPO == "BoxPlay", "GITHUB_REPO should be set to BoxPlay")
	updater.github_owner = ""
	updater.github_repo = ""
	updater.check_for_updates(false)
	_check(updater._request_mode == updater.RequestMode.NONE, "Silent check must not start HTTPRequest when unconfigured")
	_check(updater._dialog_layer == null or not updater._dialog_layer.visible, "Silent check must not open dialog when unconfigured")
	print("[PASS] Configured repo & unconfigured auto check no-op verified")

	# Manual check when unconfigured -> shows clean message and closes cleanly
	updater.check_for_updates(true)
	_check(updater._dialog_layer != null and updater._dialog_layer.visible, "Manual check when unconfigured should show status dialog")
	_check("GitHub repository is not configured in Updater.gd" in updater._status_label.text, "Status dialog should mention unconfigured repository")
	updater._on_later_pressed()
	_check(not updater._dialog_layer.visible, "Dialog should hide on LATER/CLOSE")
	print("[PASS] Unconfigured manual check dialog verified")

	# 2. Semantic version comparison
	_check(updater_script.compare_versions("v1.2.0", "1.0.0") == 1, "v1.2.0 > 1.0.0 should return 1")
	_check(updater_script.compare_versions("v1.0.0", "1.0.0") == 0, "v1.0.0 == 1.0.0 should return 0")
	_check(updater_script.compare_versions("0.9.5", "1.0.0") == -1, "0.9.5 < 1.0.0 should return -1")
	_check(updater_script.compare_versions("1.0.10", "1.0.2") == 1, "1.0.10 > 1.0.2 should return 1")
	_check(updater_script.compare_versions("V2.0.0-beta", "1.9.9") == 1, "V2.0.0-beta > 1.9.9 should return 1")
	_check(updater_script.compare_versions("1.2.3-beta.1", "1.2.3") == 0, "1.2.3-beta.1 vs 1.2.3 should strip suffix and return 0")
	_check(updater_script.compare_versions("v1.2", "1.2.0") == 0, "v1.2 == 1.2.0 should return 0")
	print("[PASS] compare_versions cases verified")

	# 3. find_exe_asset with mock GitHub Releases JSON
	var mock_release := {
		"tag_name": "v99.0.0",
		"body": "Balance fixes and 4-player LAN support.",
		"assets": [
			{
				"name": "Boxhead2Play_Linux.tar.gz",
				"size": 12000000,
				"browser_download_url": "https://example.com/linux.tar.gz",
			},
			{
				"name": "helper_tool.exe",
				"size": 500000,
				"browser_download_url": "https://example.com/helper_tool.exe",
			},
			{
				"name": "Boxhead2Play_Win64.exe",
				"size": 45000000,
				"browser_download_url": "https://example.com/Boxhead2Play_Win64.exe",
			},
		],
	}
	var chosen_asset: Dictionary = updater_script.find_exe_asset(mock_release["assets"])
	_check(chosen_asset.get("name", "") == "Boxhead2Play_Win64.exe", "find_exe_asset should prioritize Boxhead .exe asset")

	var fallback_assets := [
		{"name": "readme.txt", "browser_download_url": "https://example.com/readme.txt"},
		{"name": "installer.exe", "browser_download_url": "https://example.com/installer.exe"},
	]
	_check(updater_script.find_exe_asset(fallback_assets).get("name", "") == "installer.exe", "find_exe_asset should fall back to first .exe asset")
	_check(updater_script.find_exe_asset([{"name": "src.zip", "browser_download_url": "https://example.com/src.zip"}]).is_empty(), "find_exe_asset should return empty when no .exe exists")
	print("[PASS] find_exe_asset cases verified")

	# 4. Mock release response handling + safe editor/non-standalone guard
	var mock_json_bytes := JSON.stringify(mock_release).to_utf8_buffer()
	updater._is_manual_check = true
	updater._handle_release_check_response(HTTPRequest.RESULT_SUCCESS, 200, mock_json_bytes)
	_check(updater._dialog_layer != null and updater._dialog_layer.visible, "Dialog should open for newer mock release")
	_check(updater._pending_version == "v99.0.0", "Pending version should match mock tag_name")
	_check("Balance fixes" in updater._notes_label.text, "Release notes should be shown in dialog")
	_check(updater_script.is_editor_or_non_standalone(), "Test runner under Godot executable must detect editor/non-standalone mode")
	updater._on_update_pressed()
	_check(updater._request_mode == updater.RequestMode.NONE, "Pressing UPDATE in editor mode must not start download or overwrite godot.exe")
	updater._on_later_pressed()
	print("[PASS] Mock GitHub response & editor safety guard verified")

	# 5. build_update_bat_script generation
	var cur_exe := "C:\\Games\\Boxhead\\Boxhead2Play.exe"
	var new_exe := "C:\\Games\\Boxhead\\Boxhead2Play_new.exe"
	var bat_script: String = updater_script.build_update_bat_script(cur_exe, new_exe, 4321)
	_check("Boxhead2Play_new.exe" in bat_script, "BAT script must reference Boxhead2Play_new.exe")
	_check("move /Y" in bat_script, "BAT script must contain move /Y")
	_check("start \"\"" in bat_script, "BAT script must contain start \"\"")
	_check("del \"%~f0\"" in bat_script, "BAT script must self-delete")
	_check("4321" in bat_script and "tasklist" in bat_script, "BAT script must wait for target PID")
	print("[PASS] build_update_bat_script output verified")

	updater.queue_free()

	if _failed:
		printerr("--- UPDATER VERIFICATION FAILED ---")
		get_tree().quit(1)
	else:
		print("--- ALL UPDATER VERIFICATIONS PASSED SUCCESSFULLY ---")
		get_tree().quit(0)
