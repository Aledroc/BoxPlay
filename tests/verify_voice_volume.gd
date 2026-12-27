extends Node
const Voice=preload("res://ui/lore_voice.gd")
var failures:=0
func check(ok:bool,label:String)->void:
 print("VOICE_VOLUME ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var old:=ConfigFile.new();old.set_value("audio","sfx_volume",.2);old.save("user://legacy_voice_test.cfg")
 Settings.load_settings("user://legacy_voice_test.cfg")
 var idx:=AudioServer.get_bus_index("Voice");var sfx:=AudioServer.get_bus_index("SFX")
 check(idx>=0 and AudioServer.get_bus_send(idx)=="Master" and is_equal_approx(Settings.voice_volume,.9) and is_equal_approx(Settings.sfx_volume,.2),"legacy profile gets loud independent dialogue channel")
 var caption:=Label.new();caption.text="За тех, кто вернулся!";add_child(caption)
 Settings.sfx_volume=0.;Settings.voice_volume=.75
 var length:=Voice.say(caption,"bar_3")
 await get_tree().process_frame
 check(length>0. and Voice.is_speaking(caption) and AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(idx) and is_equal_approx(AudioServer.get_bus_volume_db(idx),linear_to_db(.75)),"real clip plays with SFX muted and Voice slider controls only voice bus")
 Voice.silence(caption)
 var screen:=load("res://screens/screen_settings.tscn").instantiate() as ScreenSettings
 add_child(screen);await get_tree().process_frame
 screen.voice_slider.value=.31;await get_tree().process_frame
 Settings.save_settings("user://voice_test.cfg");Settings.voice_volume=.9;Settings.load_settings("user://voice_test.cfg")
 screen._sync_ui_from_settings()
 screen._listen("Voice")
 var preview_ok:bool=screen._preview.stream!=null and screen._preview.bus=="Voice"
 var bounds:=Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size)
 check(is_equal_approx(Settings.voice_volume,.31) and is_equal_approx(screen.voice_slider.value,.31) and screen.voice_slider.visible and preview_ok and bounds.encloses(screen.voice_slider.get_global_rect()),"real setting persists, visible slider and actual preview")
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-voice-slider.png")
 print("VOICE_VOLUME_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
