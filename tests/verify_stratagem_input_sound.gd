extends Node
var failures:=0
var cues:Array[String]=[]
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 print("RADIO_INPUT ",label," ok=",ok)
 if not ok:failures+=1
func key(w:MissionWorld,k:Key,pressed:bool=true,echo:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=k;e.pressed=pressed;e.echo=echo
 w._unhandled_input(e)
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:PlayerEntity=w.players[0];p.set_physics_process(false);p.input_locked=false
 var c:=w.stratagem_controller
 c.slots.assign(["resupply"])
 var sm:=get_node("/root/SoundManager")
 sm.sound_active=true;sm.sfx_volume=.8
 sm.sound_played.connect(func(id:String,_pos:Vector2):
  if id.begins_with("Stratagem.Input"):cues.append(id))
 key(w,KEY_CTRL);key(w,KEY_DOWN);key(w,KEY_DOWN,true,true);key(w,KEY_DOWN);key(w,KEY_UP);key(w,KEY_RIGHT)
 check(c.armed_stratagem_id=="resupply" and cues==["Stratagem.Input.wav","Stratagem.Input.wav","Stratagem.Input.wav","Stratagem.InputReady.wav"],"real key path: three prefix taps and one confirm; echo ignored")
 c.cancel_armed();cues.clear();key(w,KEY_CTRL);key(w,KEY_LEFT);key(w,KEY_CTRL,false)
 check(c.input_buffer.is_empty() and cues==["Stratagem.InputError.wav"],"wrong symbol clears buffer and plays exactly one error cue")
 cues.clear();sm.sfx_volume=0.0;key(w,KEY_CTRL);key(w,KEY_DOWN);key(w,KEY_DOWN);key(w,KEY_UP);key(w,KEY_RIGHT)
 check(c.armed_stratagem_id=="resupply" and cues.is_empty(),"zero SFX still accepts sequence silently")
 print("RADIO_INPUT_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
