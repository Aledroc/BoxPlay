extends Node2D
# Pure digital-game fixture using the existing source sprites and item scenes.
class CursorActor extends PlayerEntity:
 var cursor:=Vector2.ZERO
 func _ready()->void:pass
 func local_game_cursor_point()->Variant:return cursor
var failures:=0
var cases:Array[Dictionary]=[]
func ck(ok:bool,label:String)->void:
 if not ok:failures+=1;printerr("FAIL ",label)
func _ready()->void:call_deferred("run")
func run()->void:
 var actor:=CursorActor.new();add_child(actor);actor.set_physics_process(false)
 actor.is_remote_controlled=true
 ck(is_equal_approx(actor.get_spread_multiplier(),1.),"standing")
 actor.is_sprinting=true;ck(actor.get_spread_multiplier()>1.,"running")
 actor.is_sprinting=false;actor.is_crouching=true;ck(actor.get_spread_multiplier()<1.,"crouching")
 actor.remote_fire_alt=true;ck(actor.get_spread_multiplier()<.6,"focus and crouch stack")
 actor.is_crouching=false;ck(actor.get_spread_multiplier()<1.,"focus")
 actor.map_open=true;ck(is_equal_approx(actor.get_spread_multiplier(),1.),"focus blocked by map")
 actor.map_open=false;actor.is_remote_controlled=false
 Input.action_press("p1_fire_alt");await get_tree().process_frame
 ck(actor.is_game_focus_held() and actor.get_spread_multiplier()<1.,"local mapped RMB focus")
 Input.action_release("p1_fire_alt");await get_tree().process_frame
 ck(not actor.is_game_focus_held(),"local mapped RMB released")
 var items:Array[WeaponBase]=[WeaponGrenade.new(),WeaponM79.new(),WeaponData.create_weapon_instance("m26"),WeaponData.create_weapon_instance("blooper_m79"),WeaponData.create_weapon_instance("m79_thumper")]
 for i in items.size():
  var item:=items[i];add_child(item);item.weapon_owner=actor
  var origin:=Vector2(500.,800.+i*500.)
  actor.cursor=origin+Vector2(80.+i*80.,30.)
  var goal:=origin+(actor.cursor-origin).limit_length(item.range_px)
  ck(item._spawn_projectiles(origin,Vector2.RIGHT),"game item spawned "+item.weapon_id)
  var proj:=get_child(get_child_count()-1) as GrenadeProjectile
  ck(is_instance_valid(proj) and proj.game_cursor_destination.distance_to(goal)<.01,"cursor selected "+item.weapon_id)
  if is_instance_valid(proj):cases.append({"item":item.weapon_id,"goal":goal,"proj":proj,"arrived":false})
 var elapsed:=0.
 while elapsed<1.6:
  await get_tree().physics_frame;elapsed+=1./60.
  for c in cases:
   if is_instance_valid(c.proj) and c.proj.global_position.distance_to(c.goal)<1.:c.arrived=true
 for c in cases:ck(c.arrived,"game cursor arrival "+c.item)
 print("GAME_CURSOR_POSTURE items=",cases.size()," failures=",failures)
 get_tree().quit(1 if failures else 0)
