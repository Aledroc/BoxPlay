extends Node
## Only action-map keyboard selection bindings, no item or combat action.
var failures:=0
func check(ok:bool,label:String)->void:
 print("INPUT_BINDINGS ",label," ok=",ok)
 if not ok:failures+=1
func key_event(key:Key)->InputEventKey:
 var e:=InputEventKey.new();e.physical_keycode=key;e.pressed=true
 return e
func _ready()->void:
 var baseline:=OS.get_cmdline_user_args().has("--baseline")
 var im:=get_node("/root/InputManager")
 var sd:=get_node("/root/SaveData")
 sd.p1_key_next_weapon=KEY_E;sd.p1_key_prev_weapon=KEY_Q
 im.register_input_actions()
 var q:=key_event(KEY_Q);var e:=key_event(KEY_E)
 var legacy:=InputMap.event_is_action(q,"p1_prev_weapon") or InputMap.event_is_action(e,"p1_next_weapon")
 if baseline:check(legacy,"reproduced legacy Q/E inventory cycle bindings")
 else:
  check(not legacy and InputMap.action_get_events("p1_next_weapon").is_empty() and InputMap.action_get_events("p1_prev_weapon").is_empty(),"old saved Q/E removed")
  for i in [1,2,3,4]:
   check(InputMap.event_is_action(key_event((KEY_0+i) as Key),im.ACTION_SELECT_PREFIX+str(i)),"direct inventory slot "+str(i)+" stays bound")
  sd.p1_key_next_weapon=KEY_Z;sd.p1_key_prev_weapon=KEY_X;im.register_input_actions()
  check(InputMap.event_is_action(key_event(KEY_Z),"p1_next_weapon") and InputMap.event_is_action(key_event(KEY_X),"p1_prev_weapon"),"independent custom keys retained")
  sd.reset_controls_to_defaults();im.register_input_actions()
  check(InputMap.action_get_events("p1_next_weapon").is_empty() and InputMap.action_get_events("p1_prev_weapon").is_empty(),"reset defaults never reintroduces Q/E")
  check(InputMap.event_is_action(key_event(KEY_PERIOD),"p2_next_weapon") and InputMap.event_is_action(key_event(KEY_COMMA),"p2_prev_weapon"),"local second-player defaults unchanged")
 print("INPUT_BINDINGS_RESULT baseline=",baseline," failures=",failures)
 get_tree().quit(1 if failures else 0)
