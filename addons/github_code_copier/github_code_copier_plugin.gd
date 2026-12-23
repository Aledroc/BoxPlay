@tool
extends EditorPlugin

const GitHubDockScript = preload("res://addons/github_code_copier/github_dock.gd")

var _main_panel: Control = null


func _enter_tree() -> void:
	_main_panel = GitHubDockScript.new()
	_main_panel.name = "GitHub"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	EditorInterface.get_editor_main_screen().add_child(_main_panel)
	_make_visible(false)


func _exit_tree() -> void:
	if _main_panel != null and is_instance_valid(_main_panel):
		_main_panel.queue_free()
		_main_panel = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _main_panel != null and is_instance_valid(_main_panel):
		_main_panel.visible = visible


func _get_plugin_name() -> String:
	return "GitHub"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"Script", &"EditorIcons")
