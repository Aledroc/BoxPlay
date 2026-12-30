extends Node
const STORAGE:=preload("res://scripts/util/PlayerProfileStorage.gd")
const WIRE:=preload("res://world/missions/field_terminal_wire.gd")
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
var checks:=0
func _ready()->void:
 _run.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1
 print("BETA_QA ","PASS " if ok else "FAIL ",label)
func _run()->void:
 if "--warehouse" in OS.get_cmdline_user_args():
  await _warehouse()
 else:
  await _profile()
 print("BETA_QA_RESULT checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
func _profile()->void:
 var expected:=STORAGE.get_documents_dir().path_join("Black Lotus Soviet Beta/settings.cfg")
 ck(ProjectSettings.get_setting("application/config/version")=="1.4.17-beta.1","beta app version")
 ck(OS.get_user_data_dir().ends_with("Godot/app_userdata/Black Lotus Soviet Beta"),"beta appdata directory")
 var sd:=get_node("/root/SaveData")
 var settings:=get_node("/root/Settings")
 ck(sd.SAVE_PATH==expected and settings.SAVE_PATH==expected and not STORAGE.is_fallback(),"both autoloads use beta Documents")
 var cfg:=ConfigFile.new()
 ck(cfg.load(expected)==OK and cfg.get_value("qa","marker","")=="BETA-LEGACY","beta migrated only its own legacy data")
 var stable:=STORAGE.get_documents_dir().path_join("Black Lotus/settings.cfg")
 var stable_cfg:=ConfigFile.new()
 ck(stable_cfg.load(stable)==OK and stable_cfg.get_value("qa","marker","")=="STABLE-DOCUMENTS","stable Documents marker preserved")
 var legacy:=ConfigFile.new()
 ck(legacy.load(STORAGE.LEGACY_PATH)==OK and legacy.get_value("qa","marker","")=="BETA-LEGACY","own source legacy remains")
 var fallback:Dictionary=STORAGE.resolve_paths("",STORAGE.LEGACY_PATH)
 ck(bool(fallback.fallback) and fallback.path==STORAGE.LEGACY_PATH,"unavailable Documents fallback stays beta")
 var backup:=SafeConfigStorage.create_versioned_backup(expected,"qa_beta")
 ck(backup==expected.get_base_dir().path_join("backups/pre_update_qa_beta.cfg") and FileAccess.file_exists(backup),"beta backup recognized")
 var updater:=get_node("/root/Updater")
 var reports:Array=[]
 updater.update_check_finished.connect(func(available:bool,ver:String):reports.append([available,ver]))
 await get_tree().create_timer(1.7).timeout
 ck(updater.BETA_UPDATES_DISABLED and updater._http_request==null and updater._request_mode==0,"automatic updater never starts")
 updater.check_for_updates(false)
 updater.check_for_updates(true)
 ck(reports.size()==2 and reports[0]==[false,""] and reports[1]==[false,""],"both manual and automatic checks explicitly blocked")
 ck(updater._http_request==null and updater._request_mode==0 and updater._pending_version.is_empty() and not updater._update_button.visible,"no stable download action")
func _warehouse()->void:
 var seed_value:=-1
 for i in range(1,80):
  var seeded:=SovietFaction.mark_seed(i,true)
  var plan:=MissionGenerator.generate(seeded,2)
  for st in plan.get("stations",[]):
   if str(st.get("objective",{}).get("mode",""))=="destroy":
    seed_value=seeded;break
  if seed_value>=0:break
 ck(seed_value>=0,"Soviet field warehouse generated")
 if seed_value<0:return
 var world:=WORLD.instantiate() as MissionWorld
 world.mission_seed=seed_value
 world.difficulty_index=2
 add_child(world)
 await get_tree().process_frame
 await get_tree().process_frame
 world.set_process(false);world._end_intro();world.phase="station"
 var obj:MissionObjective
 for task in world.objectives:
  if task.mode=="destroy":obj=task;break
 ck(obj!=null and world.is_soviet_operation(),"actual Soviet warehouse objective")
 if obj==null:world.queue_free();return
 var p:=world._get_local_player()
 p.global_position=obj.zone;world._tick_station(0.)
 var offer:=obj.field_terminal_offer()
 ck(str(offer.get("title",""))=="С-7 · ПОЛЕВОЙ СКЛАД / РАСКЛАДКА ВЕДОМОСТИ","Soviet first terminal headline")
 var opened:=world._open_field_terminal(p)
 var panel:Control=world._field_terminal
 ck(opened and panel.visible and panel._header.text=="BL-68  ·  С-7 · ПОЛЕВОЙ СКЛАД","actual panel faction heading")
 await get_tree().process_frame
 await get_tree().process_frame
 var output:=OS.get_environment("BL_BETA_WAREHOUSE_PREVIEW")
 if not output.is_empty() and DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  var img:=get_viewport().get_texture().get_image()
  ck(img.save_png(output)==OK,"rendered warehouse screenshot")
 world._close_field_terminal()
 # Isolate visual metadata from mission progression. Both stages remain original minigames.
 obj.stage=2;obj.state["warehouse_terminal_reading"]=false
 var inspect_offer:=obj.field_terminal_offer()
 ck(str(inspect_offer.get("title",""))=="С-7 · ПОЛЕВОЙ СКЛАД / ОСМОТР ПРЕДМЕТОВ","Soviet second terminal headline")
 var old_obj:=MissionObjective.new()
 old_obj.setup(self,0,{"mode":"destroy"},{},Vector2(12.,24.))
 old_obj.state["started"]=true
 var native_offer:=old_obj.field_terminal_offer()
 ck(str(native_offer.get("title","")).begins_with("СКЛАД РАНЧ ХЭНД"),"stable/infected warehouse retains existing heading")
 var mixed:Dictionary={"fto":{0:offer,1:native_offer,2:inspect_offer}}
 var unpacked:Variant=WIRE.unpack_state(WIRE.pack_state(mixed))
 ck(unpacked==mixed,"real guest wire fallback roundtrip preserves Soviet labels")
 obj=null
 world.queue_free()
 await get_tree().process_frame
