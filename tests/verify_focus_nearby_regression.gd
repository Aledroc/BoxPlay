extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("NEAR_FOCUS ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w.phase="station"
 var p:PlayerEntity=w.players[0];p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 var focus:Node=w._hud.get_node("FocusVignette");focus.set_process(false)
 var z:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity
 w.entities.add_child(z);z.set_physics_process(false)
 var frame:=get_viewport().get_visible_rect().size
 w.camera.zoom=Vector2.ONE*1.7;w.camera.force_update_scroll()
 await get_tree().process_frame
 focus._local_actor=p
 var origin:Vector2=p.get_global_transform_with_canvas().origin
 var near_px:float=p.get_global_transform_with_canvas().basis_xform(Vector2(0,focus.NEAR_SAFETY_WORLD)).length()
 focus._update_pointer_visual(.05,origin+Vector2(100,0),frame,origin,Vector2.RIGHT,near_px)
 focus._step(.25,true,true)
 z.global_position=p.global_position+Vector2(-330,0)
 focus._update_entity_presentation(.25)
 check(float(focus._presentation_alpha.get(z,1.))<.001,"far infected behind cone may hide")
 z.global_position=p.global_position+Vector2(-135,0)
 focus._update_entity_presentation(.001)
 check(not focus._presentation_alpha.has(z) and z.visible and focus._near_radius_px>=near_px,"approaching infected immediately visible at high zoom")
 focus._step(.25,false,true);focus._update_entity_presentation(.01)
 check(focus._presentation_alpha.is_empty() and z.visible and not focus._shade.visible,"release restores entire local presentation")
 print("NEAR_FOCUS_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
