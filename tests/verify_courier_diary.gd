extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("COURIER_DIARY ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld,shift:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;w._input(e)
func run()->void:
 var seed_value:=-1
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--seed="):seed_value=int(arg.get_slice("=",1))
 for seed in range(2,151):
  if seed_value>0:break
  var summary:=MissionGenerator.generate_summary(seed,2)
  if "side_sam" in summary.side_types and summary.stations.any(func(st):return st.objective.mode=="search"):seed_value=seed;break
 if seed_value<0:check(false,"generated search + diary");get_tree().quit(1);return
 print("COURIER_DIARY seed=",seed_value)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=false;add_child(w)
 for i in 15:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for z in w.enemies():z.queue_free()
 await get_tree().process_frame
 var obj:MissionObjective
 var job:RefCounted
 for task in w.objectives:
  if task.mode=="search":obj=task;break
 for j in w.side_jobs:
  if j.id=="side_sam":job=j;break
 if not is_instance_valid(obj) or not is_instance_valid(job):check(false,"actual objective pair");get_tree().quit(1);return
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 w.station_index=obj.index;p.global_position=obj.zone;w._tick_station(0.)
 for i in 6:
  if obj.stage>=obj.route.size():break
  p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
  for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
  if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
 if obj.cargo.is_empty():check(false,"actual cache hand cargo");get_tree().quit(1);return
 # Use the actual explicit weather post and receipt, not a fake object.
 w.field_terminals_enabled=true
 for i in 12:
  job.tick(.5)
  if job.ready:break
  await get_tree().physics_frame
 if not job.ready:print("LAYOUT_DIAG ",job.zone," ",job.book_pos," ",job.receiver_pos," landing=",w.landing_pos);check(false,"actual diary terrain");get_tree().quit(1);return
 p.global_position=job.zone;press(w);job.tick(4.1)
 check(job.stage==1 and job.book.visible,"existing weather post reveals journal")
 var book:Sprite2D=job.book;var first:Dictionary=obj.cargo[0]
 var origin:=w.landing_pos+Vector2(140,0)
 var m:=w.field_packs;var c:RefCounted=m.courier
 p.global_position=origin;var uid:int=m.deliver("pack_courier",origin,{"branch_id":"a","pack_level":3})
 p.global_position=m.packs[uid].pos;press(w)
 p.set_meta("operation_backwear_animate",false)
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 p.global_position=first.box.global_position;obj.tick(.1)
 check(first.carrier==p and p.carrying_cargo and m._owned(1)==uid,"real hand cargo, separate worn pack")
 p.global_position=job.book_pos;press(w)
 var loaded:bool=job.carrier==p and job.courier_id==uid and not book.visible and first.carrier==p and p.carrying_cargo and p.cargo_texture==first.box.texture and int(m.packs[uid].charges)==0
 check(loaded and c.owns_diary(uid,job,p) and job.pack().size()==15 and bool(job.pack()[2]&128),"same diary in pack; no copy or replacement of hands")
 if not loaded:print("DIAG ",m.action_for(p)," offer=",w._nearest_archive_action(p,48.,true)," job=",job.stage," owner=",job.carrier_slot," pos=",p.global_position);get_tree().quit(1);return
 # Shift twice with A2; ordinary cargo must not be dropped.
 press(w,true);var guarded:bool=job.courier_id==uid
 press(w,true)
 check(guarded and job.courier_id==0 and job.book==book and book.visible and w.mission_cargo_ground_valid(job.book_pos) and first.carrier==p and p.carrying_cargo and m._owned(1)==0,"safe guarded release restores journal only")
 var pack_pos:Vector2=m.packs[uid].pos
 # Put the hand parcel aside before wearing the released pack.
 for i in 12:
  var candidate:=pack_pos+Vector2.from_angle(TAU*float(i)/12.)*90.
  if w.mission_cargo_ground_valid(candidate) and candidate.distance_to(job.book_pos)>40.:p.global_position=candidate;break
 obj.put_down(p);job.tick(.1)
 p.global_position=pack_pos;obj.tick(.1);press(w)
 p.set_meta("operation_backwear_animate",false)
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 p.global_position=first.box.global_position;obj.tick(.1);p.global_position=job.book_pos;m.tick(.8);press(w)
 check(job.courier_id==uid and job.book==book and first.carrier==p,"recover same journal without new instances")
 if job.courier_id!=uid:print("RECOVERY ",m.action_for(p)," first=",first.carrier," pos=",p.global_position," book=",job.book_pos);get_tree().quit(1);return
 # A3 expands only journal desk receipt. The hand cargo survives.
 p.global_position=job.receiver_pos+Vector2(49,0)
 job.tick(.1);w._update_dispatch_prompt(p)
 check(job.physical_offer(2).radius==54. and w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("СВЯЗКИ"),"actual expanded desk prompt")
 press(w);job.tick(2.1)
 check(job.done and job.book==book and job.book.visible and int(m.packs[uid].charges)==1 and first.carrier==p and p.carrying_cargo and p.cargo_texture==first.box.texture and w._side_bonus()==job.bonus_xp,"ordinary receipt retains original hand cargo and grants only original bonus")
 p.global_position=obj.dropoff;obj.tick(.1)
 check(int(obj.state.delivered)==1 and not p.carrying_cargo,"original search delivery remains functional")
 print("COURIER_DIARY_RESULT seed=",seed_value," failures=",failures);get_tree().quit(1 if failures else 0)
