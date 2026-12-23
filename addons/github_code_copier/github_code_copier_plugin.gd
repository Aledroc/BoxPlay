@tool
extends EditorPlugin

const GitHubDockScript = preload("res://addons/github_code_copier/github_dock.gd")

var _dock: Control = null


func _enter_tree() -> void:
	_dock = GitHubDockScript.new()
	_dock.name = "GitHub Code"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null and is_instance_valid(_dock):
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
