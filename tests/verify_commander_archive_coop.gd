extends Node
## Actual generated fictional archive, safe document interactions only.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(msg)
func _ready()->void:run.call_deferred()
func run()->void:
 var seed_value:=-1
 for seed in [777,3,4242,1,5,42]:
  for st in MissionGenerator.generate(seed,2).get("stations",[]):
   if str(st.get("objective",{}).get("mode",""))=="boss":
    seed_value=seed;break
  if seed_value>=0:break
 ck(seed_value>=0,"actual generated mission");if_failed_finish()
 if seed_value<0:return
 var w:=SCENE.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=false;add_child(w)
 await get_tree().process_frame;await get_tree().process_frame
 w.set_process(false);w.phase="station"
 for n in w.entities.get_children():
  if n is CreatureBase and not n is PlayerEntity:n.set_process(false);n.set_physics_process(false)
 var obj:MissionObjective
 for o in w.objectives:
  if o.mode=="boss":obj=o;break
 ck(obj!=null,"real archive objective")
 if obj==null:finish();return
 var p:=w._get_local_player()
 p.global_position=obj.zone;w._tick_station(0.)
 p.global_position=obj.checkpoint;obj.tick(float(obj.route[0][3])+.1)
 ck(obj.stage==1 and obj.cargo.size()==1,"existing first document/checkpoint")
 if obj.cargo.is_empty():finish();return
 p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
 p.global_position=obj.dropoff;obj.tick(.1)
 ck(obj.stage==2 and obj.state.archive_times==[0.,0.,0.],"archive opened")
 var points:Array=obj.state.archive_points
 var per:=float(obj.route[2][3])/3.
 ck(w._archive_role_records().size()==3 and w._pack_archive_roles().size()==21,"three separate map roles")
 p.global_position=points[2];obj.tick(per*.5)
 ck(obj.state.archive_times==[0.,0.,per*.5],"solo can begin third record first")
 w._update_commander_visuals()
 var art:=obj.station_prop.get_node("CommanderArchiveVisual")
 ck(art.archive_marks==[0.,0.,.5],"exact third mark alone illuminates")
 var rings:=w._collect_objective_rings()
 var count:=0
 for ring in rings:
  for i in 3:
   if Vector2(ring.x,ring.y).distance_to(points[i])<.001 and is_equal_approx(ring.z,35.):count+=1
 ck(count==3,"three truthful physical coordinate rings")
 var out:=OS.get_environment("ARCHIVE_DIAG")
 if not out.is_empty():
  DirAccess.make_dir_recursive_absolute(out)
  art.table.texture.get_image().save_png(out.path_join("archive.png"))
  var records:Array=[]
  for role in w._archive_role_records():
   records.append({"entry":role.entry,"relative":[role.pos.x-obj.zone.x,role.pos.y-obj.zone.y],"progress":role.progress})
  var data={"marks":art.archive_marks,"records":records,"parent_scale":[obj.station_prop.scale.x,obj.station_prop.scale.y],"table_offset":[art.table.position.x,art.table.position.y],"table_scale":art.table.scale.x}
  var f:=FileAccess.open(out.path_join("data.json"),FileAccess.WRITE)
  if f:f.store_string(JSON.stringify(data))

 p.global_position=obj.zone+Vector2(0.,250.);obj.tick(2.)
 ck(obj.state.archive_times==[0.,0.,per*.5],"leave unfinished record, keep progress")
 p.global_position=points[0];obj.tick(per)
 ck(obj.state.archive_step==1 and obj.state.archive_times==[per,0.,per*.5],"first record completion independent")
 var pack:=w._pack_archive_roles()
 ck(pack.size()==21 and pack[6]==255 and pack[13]==0 and pack[20]==128,"three progress values encoded independently")
 p.global_position=points[2];obj.tick(per*.5)
 ck(obj.state.archive_step==2,"return to previous partial record")
 p.global_position=points[1];obj.tick(per)
 ck(obj.stage==3 and obj.state.archive_step==3,"all document checks accepted; stop before existing final")
 ck(w._archive_role_records().is_empty() and not w.get_mission_state().has("apr"),"role markers clear at transition")
 finish()
func if_failed_finish()->void:
 if failures:finish()
func finish()->void:
 print("ARCHIVE_COOP_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
