extends Node
var failures:=0
func ck(ok:bool,what:String)->void:
 print("SQUAD_MAP ",what," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var map:=MissionHud.MissionMinimap.new();add_child(map);map.size=Vector2(400.,400.);map.show_labels=true
 var world_size:=Vector2(4000.,4000.)
 var positions:Array[Vector2]=[Vector2(100,300),Vector2(1200,1100),Vector2(2100,1900)]
 var slots:Array[int]=[1,3,4]
 map.set_data(world_size,positions,[],Vector2.ZERO,false,[],slots,3)
 var groups:=map._player_marker_groups(map._viewer_center(),880.)
 ck(groups.size()==3 and groups[0].slots==PackedInt32Array([1]) and groups[1].slots==PackedInt32Array([3]) and groups[1].local and not groups[0].local and groups[2].slots==PackedInt32Array([4]) and map._viewer_center()==positions[1],"stable slot labels and local center even with a missing slot")
 # Death and movement into same vehicle. Both occupants stay identifiable.
 var paired:Array[Vector2]=[Vector2(2100,1900),Vector2(2103,1906)]
 var survivors:Array[int]=[3,4]
 map.set_data(world_size,paired,[],Vector2.ZERO,false,[],survivors,3)
 groups=map._player_marker_groups(map._viewer_center(),880.)
 ck(groups.size()==1 and groups[0].slots==PackedInt32Array([3,4]) and groups[0].local and groups[0].pos.is_equal_approx(Vector2(210,190)),"coincident teammates group, no renumbering after death")
 # Local player dead: remaining teammate is never called 'you', local radar
 # has a sensible surviving fallback; legacy map still supports old caller.
 var lone:Array[Vector2]=[Vector2(2400,1800)]
 var lone_slots:Array[int]=[4]
 map.set_data(world_size,lone,[],Vector2.ZERO,false,[],lone_slots,3)
 groups=map._player_marker_groups(map._viewer_center(),880.)
 var dead_ok:bool=groups.size()==1 and groups[0].slots==PackedInt32Array([4]) and not groups[0].local and map._viewer_center()==lone[0]
 map.set_data(world_size,lone,[],Vector2.ZERO,false,[])
 groups=map._player_marker_groups(map._viewer_center(),880.)
 ck(dead_ok and groups.size()==1 and groups[0].slots.is_empty() and not groups[0].local,"dead local and legacy callers remain honest")
 print("SQUAD_MAP_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
