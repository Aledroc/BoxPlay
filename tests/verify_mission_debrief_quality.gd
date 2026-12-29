extends Node
var failures:=0
func check(ok:bool,caption:String)->void:
 print("DEBRIEF_QUALITY ",caption," ok=",ok)
 if not ok:failures+=1

func goal(kind:String,caption:String,outcome:String,rescued:int=0)->MissionObjective:
 var o:=MissionObjective.new()
 o.mode=kind;o.definition={"title":caption};o.params={"count":2}
 o.state={"rescued":rescued,"rescue_partial":kind=="rescue" and rescued==1}
 o.done=outcome in ["done","partial"];o.failed=outcome=="failed"
 return o

func _ready()->void:run.call_deferred()

func run()->void:
 # Real summary builder with controlled outcomes, not hand-written XP.
 var w:=MissionWorld.new()
 w.difficulty_index=2
 w.objectives.assign([goal("rescue","СПАСЕНИЕ","partial",1),goal("search","ТАЙНИКИ","failed"),goal("flag","ЗАХВАТ","unresolved")])
 w._evacuated_slots.assign([1])
 var side:=preload("res://world/missions/mission_side_objective.gd").new()
 side.id="side_cache";side.title="СХРОН СНАБЖЕНИЯ";side.bonus_xp=120;side.done=true;w.side_jobs.append(side)
 var known:=preload("res://world/missions/mission_side_objective.gd").new()
 known.id="side_cache";known.title="ПОЛЕВОЙ СХРОН";known.bonus_xp=120;w.side_jobs.append(known);w._side_intel_known[1]=true
 var hidden:=preload("res://world/missions/mission_side_objective.gd").new()
 hidden.id="side_cache";hidden.title="СКРЫТАЯ ИНФОРМАЦИЯ";hidden.bonus_xp=120;w.side_jobs.append(hidden)
 w.extracted_trophies={"dogtag":3,"intel":2,"blackbox":1}
 w.station_modifier_states=[{"state":"cleared","mods":[{}]},{"state":"active","mods":[{}]}]
 var summary:=w.build_mission_summary(true,false)
 summary.evacuation_squad_size=2
 summary.rank_result={"new_xp":int(summary.xp_breakdown.total_xp),"new_rank":2,"old_rank":1,"ranked_up":true,"newly_unlocked":[{"name":"M1 Carbine"}]}
 var d:=load("res://screens/screen_debrief.tscn").instantiate() as ScreenDebrief
 add_child(d);d.setup_mission_debrief(summary)
 for i in 12:await get_tree().process_frame
 var rows:Array=summary.objective_report
 var values:Dictionary=summary.xp_breakdown
 var texts:=collect_labels(d._mission_dossier)
 var ledger:=int(values.objective_xp)+int(values.rescue_bonus)+int(values.modifier_bonus)+int(values.side_bonus)+int(values.random_bonus)-int(values.death_penalty)
 check(rows.size()==3 and rows[0].outcome=="partial" and rows[1].outcome=="failed" and rows[2].outcome=="unfinished" and ledger==values.total_xp and values.side_bonus==120 and summary.side_total==3 and summary.side_report.size()==3 and summary.side_report[0].name=="СХРОН СНАБЖЕНИЯ" and summary.side_report[0].outcome=="complete" and summary.side_report[1].outcome=="unfinished" and summary.side_report[2].name=="РАЙОН 03" and summary.side_report[2].outcome=="unknown" and texts.contains("ВЫПОЛНЕНО · +120 XP") and texts.contains("НЕ РАЗВЕДАНО") and not texts.contains("СКРЫТАЯ ИНФОРМАЦИЯ") and d.title_label.text=="ЭВАКУАЦИЯ ЧАСТИЧНАЯ · 1/2" and texts.contains("ЧАСТИЧНО 1/2") and texts.contains("ПРОВАЛЕНО") and texts.contains("НЕ ЗАКРЫТО") and texts.contains("M1 Carbine") and fit(d) and unlock_fits(d),"actual summary for partly rescued, failed, unfinished objectives; exact XP and partial evacuation")
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/debrief-partial.png")
 # Same real builder after failed evacuation; objective XP remains earned,
 # but no delivered trophies or side XP is invented.
 w._evacuated_slots.clear();w.extracted_trophies={"dogtag":0,"intel":0,"blackbox":0}
 var failed:=w.build_mission_summary(false,false)
 failed.evacuation_squad_size=2;failed.rank_result={"new_xp":int(failed.xp_breakdown.total_xp)}
 d.setup_mission_debrief(failed)
 for i in 12:await get_tree().process_frame
 texts=collect_labels(d._mission_dossier)
 check(d.title_label.text=="ЭВАКУАЦИЯ СОРВАНА · 0/2" and failed.xp_breakdown.total_xp>0 and failed.xp_breakdown.side_bonus==0 and failed.side_completed.size()==1 and failed.extracted_trophies.dogtag==0 and texts.contains("трофеи с поля не доставлены") and texts.contains("ВЫПОЛНЕНО · +0 XP") and not texts.contains("ВЫПОЛНЕНО · +120 XP") and d._mission_dossier.find_child("Trophy_dogtag",true,false).text=="0" and fit(d),"failed extraction does not falsify objective rewards or delivered cargo")
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/debrief-failed.png")
 var not_boarded:=w.build_mission_summary(true,false)
 not_boarded.evacuation_squad_size=2;not_boarded.evacuated_slots=[2]
 d.setup_mission_debrief(not_boarded)
 for i in 12:await get_tree().process_frame
 texts=collect_labels(d._mission_dossier)
 check(not_boarded.xp_breakdown.side_bonus==0 and texts.contains("ВЫПОЛНЕНО · +0 XP") and texts.contains("требуется личная эвакуация") and not texts.contains("ВЫПОЛНЕНО · +120 XP") and fit(d),"successful squad extraction does not award unboarded player's optional XP")
 w.objectives.clear();w.side_jobs.clear();w.free();d.queue_free();await get_tree().process_frame
 print("DEBRIEF_QUALITY_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)

func collect_labels(root:Node)->String:
 var out:=""
 for node in root.find_children("*","Label",true,false):
  if node is Label and node.is_visible_in_tree():out+=node.text+"\n"
 return out
func fit(d:ScreenDebrief)->bool:
 var area:=get_viewport().get_visible_rect()
 var r:=d._mission_dossier.get_global_rect()
 var footer:=d.menu_button.get_global_rect()
 print("DEBRIEF_LAYOUT view=",area," panel=",r," button=",footer," scroll=",d._mission_dossier.find_child("ReportScroll",true,false).get_global_rect())
 return area.grow(1.).encloses(r) and area.grow(1.).encloses(footer) and d.menu_button.is_visible_in_tree()

func unlock_fits(d:ScreenDebrief)->bool:
 var l:=d._mission_dossier.find_child("RankUnlocks",true,false) as Label
 var scroll:=d._mission_dossier.find_child("ReportScroll",true,false) as ScrollContainer
 return is_instance_valid(l) and scroll.get_global_rect().grow(1.).encloses(l.get_global_rect())
