extends Node2D
## Three inventory-only scenarios through the actual crate pickup.
var failures:=0
var collected:int=0
var last_result:Dictionary={}
func check(ok:bool,label:String)->void:
 print("SUPPLY ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func frames()->void:
 for i in 4:await get_tree().physics_frame
 await get_tree().process_frame
func actor(at:Vector2)->PlayerEntity:
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 p.position=at;add_child(p);p.set_physics_process(false)
 p.configure_operation_slots(["shotgun","pistol","grenade"],false)
 return p
func crate(at:Vector2,delivered:bool)->SupplyPickup:
 var pk:=load("res://objects/supply_pickup.tscn").instantiate() as SupplyPickup
 pk.position=at;pk.delete_on_pickup=false;pk.prefer_primary_inventory=delivered;add_child(pk)
 pk.picked_up.connect(func(_crate,_player,result):collected+=1;last_result=result)
 return pk
func empty_item(w:WeaponBase)->void:
 w.ammo=0
 if w.uses_magazines():w.mag_ammo=0;w.magazines_left=0
func full(w:WeaponBase)->bool:
 return w.ammo==w.max_ammo and (not w.uses_magazines() or w.mag_count<0 or (w.mag_ammo==w.mag_size and w.magazines_left==w.mag_count-1))
func run()->void:
 var p:=actor(Vector2(100,100))
 var q:=actor(Vector2(700,100))
 var shared:=crate(Vector2(400,100),false)
 p.global_position=shared.global_position
 await frames()
 var saved:bool=shared.is_available and shared.visible and collected==0
 var q_primary:WeaponBase=q.operation_slots[1]
 empty_item(q_primary)
 q.global_position=shared.global_position
 await frames()
 var handed_off:bool=saved and not shared.is_available and collected==1 and full(q_primary)
 # Both actors remain overlapping when a persistent crate respawns.
 # The first full actor must not prevent the second from receiving it.
 empty_item(q_primary)
 shared._set_available(true);shared._check_overlapping_players()
 check(handed_off and not shared.is_available and collected==2 and full(q_primary),"fully supplied player leaves same real crate for needy second actor, including respawn overlap")
 p.global_position=Vector2(100,300);q.global_position=Vector2(700,300)
 p.health=p.max_health-30.;p.medkits=1
 var medical:=crate(Vector2(400,300),true)
 var before:=collected
 p.global_position=medical.global_position
 await frames()
 var healed:=p.health==p.max_health and p.medkits==p.MAX_MEDKITS and not medical.is_available and collected==before+1
 p.global_position=Vector2(100,500);p.medkits=1
 var just_medkits:=crate(Vector2(400,500),false)
 before=collected
 p.global_position=just_medkits.global_position
 await frames()
 check(healed and p.medkits==p.MAX_MEDKITS and not just_medkits.is_available and collected==before+1 and bool(last_result.get("applied",false)),"full ammo still restores missing health and medkits, including medkit-only need")
 p.global_position=Vector2(100,700);q.global_position=Vector2(700,700)
 p.select_weapon_by_slot(2)
 var primary:WeaponBase=p.operation_slots[1]
 var selected_before:=p.operation_selected_slot
 var support:=MissionWorld._make_weapon("m79")
 var equipped:=p.equip_operation_support(support)
 var secondary:WeaponBase=p.operation_slots[2]
 var grenade:WeaponBase=p.operation_grenade
 var items:Array[WeaponBase]=[primary,secondary,support,grenade]
 for item in items:
  if item.max_ammo>0:empty_item(item)
 var delivered:=crate(Vector2(400,700),true)
 p.global_position=delivered.global_position
 await frames()
 var all_full:bool=equipped and items.all(func(w):return w.max_ammo<=0 or full(w)) and p.operation_selected_slot==selected_before and not delivered.is_available
 p.global_position=Vector2(100,900);q.global_position=Vector2(700,900)
 empty_item(q_primary);empty_item(q.operation_grenade)
 var no_support:=crate(Vector2(400,900),false)
 q.global_position=no_support.global_position
 await frames()
 check(all_full and full(q_primary) and full(q.operation_grenade) and not q.operation_slots.has(3) and not no_support.is_available,"both real crate types fill carried inventories, no support created or selection changed")
 print("SUPPLY_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
