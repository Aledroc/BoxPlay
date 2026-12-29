extends Node
var failures:=0
var beep_count:=0
func ck(ok:bool,msg:String)->void:
 print("ECHO ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var sd:=get_node("/root/SaveData")
 var old:Dictionary=sd.progress.duplicate(true);sd.progress=sd._default_progress()
 var nm:=get_node("/root/NetworkManager")
 ck(not nm._preparation_choices("grenade",{"rank":2}).has("signal_decoy") and nm._preparation_choices("grenade",{"rank":3}).has("signal_decoy") and "signal_decoy" in ProgressionData.get_unlocks_for_rank(3),"rank gate and progression entry")
 var ui:=load("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen;add_child(ui)
 ui.open_loadout({1:{"name":"QA","rank":1,"ready":false}},1);ui._open_weapon(2);ui._inspect("signal_decoy")
 await get_tree().process_frame
 ck(ui._drawer_pick.disabled and ui._drawer_icon.texture!=null and ui._drawer_stats.text.contains("3 ШТ."),"locked native card shows actual reserve")
 sd.progress.xp=int(ProgressionData.get_rank_entry(3).xp_required);ui._inspect("signal_decoy")
 ck(not ui._drawer_pick.disabled,"unlock rank enables selection")
 ui.queue_free();await get_tree().process_frame
 nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(650,650)
 var cap_ok:=true
 for id in ["grenade","m26","m18_smoke","m34_wp","claymore","dynamite","signal_decoy"]:
  p.configure_operation_slots(["shotgun","pistol",id]);var item:=p.operation_grenade;var cap:=WeaponData.operation_grenade_capacity(id)
  cap_ok=cap_ok and item.ammo==cap and item.max_ammo==cap and not item.uses_magazines()
  item.ammo=cap-2;item.add_ammo(1);cap_ok=cap_ok and item.ammo==cap-1
 ck(cap_ok,"all G-card caps fit operation and one supply adds exactly one")
 var upgrade:=MissionWorld._make_weapon("signal_decoy");WeaponData.prepare_operation_grenade(upgrade);UpgradeManager.apply_to_weapon(upgrade,3)
 ck(upgrade.max_ammo==4 and is_equal_approx(upgrade.game_effect_time_mult,1.5),"three unique effects actually add stock and duration");upgrade.free()
 p.configure_operation_slots(["shotgun","pistol","signal_decoy"])
 p.global_position=w.landing_pos+Vector2(140,0)
 var at:=p.global_position+Vector2(80,0)
 if not w.is_spawn_pos_walkable(at,12.):at=p.global_position
 var m:=w.field_devices
 get_node("/root/SoundManager").sound_played.connect(func(id:String,_pos:Vector2):if id=="Field.Echo.Beep.wav":beep_count+=1)
 var chosen:=p.set_operation_grenade_selection(true);var before:=p.operation_grenade.ammo
 var ok:=p.throw_operation_grenade(at);p.set_operation_grenade_selection(false)
 if not ok or m.devices.is_empty():ck(false,"actual utility activation");get_tree().quit(1);return
 var id:int=m.devices.keys()[0];var r:Dictionary=m.devices[id];at=r.pos
 ck(chosen and p.operation_grenade.ammo==before-1 and r.kind=="signal_decoy" and not r.active and m.art.has(id),"one actual G resource; finite visual arrival")
 var actors:Array=[]
 for name in ["normal","brute","runner","spitter","screamer","bomber","tank","swamper"]:
  var z:=w.spawn_monster(at+Vector2(25+actors.size()*5,10),name,0,false) as ZombieEntity
  if z==null:continue
  if "submerged" in z:z.submerged=false
  z.set_physics_process(false);actors.append(z)
 var far:=w.spawn_zombie(at+Vector2(500,0),"normal",false);far.set_physics_process(false)
 var far_hp:=far.health
 m.tick(.4)
 var root:Node2D=m.art[id];var hps:Dictionary={}
 var prop:=root.get_node("Prop") as Sprite2D
 var lamp:=root.get_node("Indicator") as Polygon2D
 var sprite:=load("res://assets/weapons/sprites/signal_decoy.png") as Texture2D
 var icon:=load("res://assets/weapons/icons/signal_decoy.png") as Texture2D
 var held:=load("res://assets/weapons/held_hd/signal_decoy.png") as Texture2D
 var pixels:PackedByteArray=sprite.get_image().get_data()
 var world_img:=prop.texture.get_image()
 var bounds:=world_img.get_used_rect()
 ck(sprite.get_size()==Vector2(128,128) and icon.get_image().get_data()==pixels and held.get_image().get_data()==pixels and prop.texture.resource_path.ends_with("signal_decoy.svg") and bounds.size.x>bounds.size.y,"new elongated native silhouette in ground, inventory and held sprite")
 ck(lamp.color==Color("#ff5947") and lamp.visible and lamp.position.distance_to(prop.position+Vector2(29.3,-29.6)*prop.scale)<.001,"actual pulsing indicator follows painted lens")
 for z in actors:
  hps[z]=z.health;z._find_nearest_target()
 ck(actors.size()==8 and actors.all(func(z):return z.current_target==root and z.has_signal_decoy()) and not far.has_signal_decoy(),"all eight active nearby fictional types prefer noise, distant actor does not")
 for i in 10:m.tick(.10)
 var early:=beep_count
 for i in 60:m.tick(.1)
 var late_start:=beep_count
 for i in 6:m.tick(.1)
 ck(beep_count>late_start and late_start>early,"positional beep cadence reaches final rapid stage")
 for i in 10:m.tick(.1)
 ck(not m.devices.has(id) and not m.art.has(id) and is_instance_valid(m.get_node_or_null("SignalDecoyBurst")) and actors.all(func(z):return not z.has_signal_decoy() and z.health<float(hps[z])) and is_equal_approx(far.health,far_hp),"expiry releases lure and plays one visible arcade burst; nearby infected lose game HP, distant actor unaffected")
 sd.progress=old;print("ECHO_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
