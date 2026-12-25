extends Node2D
## Inventory bookkeeping only: no item is used, fired or reloaded.
var failures:=0
var baseline:=false
func check(ok:bool,label:String)->void:
 print("SUPPLY ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 baseline=OS.get_cmdline_user_args().has("--baseline")
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 add_child(p);p.set_physics_process(false)
 p.configure_operation_slots(["shotgun","pistol","grenade"],false)
 p.select_weapon_by_slot(2)
 var primary:WeaponBase=p.operation_slots[1]
 var selected_before:=p.operation_selected_slot
 var missed:=0
 for i in range(12):
  seed(i+17)
  p.health=p.max_health*.6
  primary.ammo=0
  if primary.uses_magazines():
   primary.magazines_left=0;primary.mag_ammo=0
  var pk:=load("res://objects/supply_pickup.tscn").instantiate() as SupplyPickup
  pk.delete_on_pickup=true
  if "prefer_primary_inventory" in pk:pk.set("prefer_primary_inventory",true)
  add_child(pk);pk._collect_by(p)
  if primary.ammo<=0:missed+=1
  if not baseline:
   check(primary.ammo>0 and primary.ammo<=primary.max_ammo,"primary reserve replenished sample "+str(i))
   check(p.operation_selected_slot==selected_before and not pk.is_available,"one spent crate, selected item unchanged "+str(i))
  await get_tree().process_frame
 if baseline:
  print("SUPPLY_BASELINE missed=",missed,"/12")
  check(missed>0,"random legacy pickup can leave primary reserve empty")
 else:
  check(missed==0,"all twelve supplies replenished empty primary")
 print("SUPPLY_RESULT baseline=",baseline," failures=",failures)
 get_tree().quit(1 if failures else 0)
