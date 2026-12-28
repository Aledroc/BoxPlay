extends RefCounted
## One bounded, local diagnostic for native crashes during scene transition.
## Do not record user input, identities, paths, or networking addresses.
const PATH:="user://mission_launch_trace.txt"
static var _active:=false
static var _started:=0

static func begin(seed_value:int,difficulty:int,late_join:bool)->void:
	_started=Time.get_ticks_msec()
	var file:=FileAccess.open(PATH,FileAccess.WRITE)
	_active=file!=null
	if not _active:return
	var driver:=str(RenderingServer.call("get_current_rendering_driver_name")) if RenderingServer.has_method("get_current_rendering_driver_name") else str(ProjectSettings.get_setting("rendering/renderer/rendering_method","unknown"))
	file.store_line("Black Lotus %s | %s | %s | seed=%d level=%d late_join=%s | renderer=%s"%[ProjectSettings.get_setting("application/config/version","unknown"),Engine.get_version_info().get("string","unknown"),OS.get_name(),seed_value,difficulty+1,late_join,driver])
	file.flush();file.close()
	mark("launch_requested")

static func mark(stage:String)->void:
	if not _active:return
	var file:=FileAccess.open(PATH,FileAccess.READ_WRITE)
	if file==null:return
	file.seek_end()
	file.store_line("%d ms | %s"%[Time.get_ticks_msec()-_started,stage])
	# Intentionally synchronous: only a few transitions, never each frame.
	# Closing after every marker preserves it even if the native binary dies.
	file.flush();file.close()
	print("MISSION_LAUNCH_TRACE ",stage)

static func finish()->void:
	mark("landing_complete")
	_active=false
