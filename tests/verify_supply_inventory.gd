extends Node2D
## Three inventory-only scenarios through the actual crate pickup.
var failures:=0
func check(ok:bool,label:String)->void:
 print("SUPPLY ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func pickup(p:PlayerEntity,delivered:bool)->void:
 var pk:=load("res://objects/supply_pickup.tscn").instantiate() as SupplyPickup
 pk.delete_on_pickup=true;pk.prefer_primary_inventory=delivered;add_child(pk);pk._collect_by(p)
func empty_item(w:WeaponBase)->void:
 w.ammo=0
 if w.uses_magazines():w.mag_ammo=0;w.magazines_left=0
func full(w:WeaponBase)->bool:
 return w.ammo==w.max_ammo and (not w.uses_magazines() or w.mag_count<0 or (w.mag_ammo==w.mag_size and w.magazines_left==w.mag_count-1))
func run()->void:
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 add_child(p);p.set_physics_process(false)
 p.configure_operation_slots(["shotgun","pistol","grenade"],false)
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
 pickup(p,true)
 check(equipped and items.all(func(w):return w.max_ammo<=0 or full(w)) and p.operation_selected_slot==selected_before,"delivered crate fills all four carried inventories without reselecting")
 empty_item(support);empty_item(grenade)
 pickup(p,false)
 check(full(support) and full(grenade) and full(primary),"ordinary mission crate refills support and grenades, primary unchanged")
 await get_tree().process_frame
 p.configure_operation_slots(["shotgun","pistol","grenade"],false)
 var fresh:WeaponBase=p.operation_slots[1];empty_item(fresh);empty_item(p.operation_grenade)
 pickup(p,true)
 check(full(fresh) and full(p.operation_grenade) and not p.operation_slots.has(3),"empty support slot remains empty, other inventories refill")
 print("SUPPLY_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
