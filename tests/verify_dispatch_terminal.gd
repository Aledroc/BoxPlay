extends Node
## Existing fictional supply receipts. Test independent physical E actions
## before the original registry, and automatic processing away from desk.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var failed:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("DISPATCH_PHYSICAL ",label," ok=",ok)
	if not ok:failed+=1
func press_e(w:MissionWorld)->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;w._input(e)
func _run()->void:
	var picked:=-1
	for seed_value in range(1,81):
		if MissionGenerator.generate_summary(seed_value,2).stations.any(func(st):return str(st.objective.mode)=="deliver"):picked=seed_value;break
	if picked<0:get_tree().quit(1);return
	var w:=SCENE.instantiate() as MissionWorld
	w.mission_seed=picked;w.difficulty_index=2
	add_child(w)
	var until:=Time.get_ticks_msec()+60000
	while w.phase!="station" and Time.get_ticks_msec()<until:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="deliver":obj=task;break
	if not is_instance_valid(obj):get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
	var desk:Vector2=obj.state.dispatch_base
	var points:Array=obj.state.dispatch_points
	p.global_position=desk;w._tick_station(0.)
	check(obj.state.started and w._dispatch_action_options(obj).size()==4 and obj.field_terminal_offer().is_empty(),"actual desk and all three receipts available independently")
	check(not w._perform_dispatch_action(p,obj.index*4+3),"distant request rejected")
	p.global_position=points[2];obj.tick(.2)
	check(obj.state.dispatch_count==0,"merely approaching a receipt no longer collects it")
	press_e(w)
	check(obj.state.dispatch_count==1 and not obj.state.dispatch_terminal_started and not obj.state.dispatch_papers[2].visible and not p.input_locked,"solo E takes actual receipt before journal")
	check(not w._perform_dispatch_action(p,obj.index*4+3),"duplicate receipt rejected")
	p.global_position=desk;press_e(w)
	check(obj.state.dispatch_terminal_started and not p.input_locked and obj.field_terminal_offer().is_empty(),"journal opens independently; no generic ledger popup")
	for i in [0,1]:
		p.global_position=points[i];press_e(w)
	check(obj.state.dispatch_count==3 and obj.state.dispatch_desk.texture==MissionObjective.DISPATCH_DESK_ART[3] and obj.field_terminal_offer().get("key","")=="dispatch_receipts","all three named receipts and real desk unlock original final registry")
	p.global_position=desk;press_e(w)
	var panel:Control=w._field_terminal
	var opened:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="dispatch_receipts" and panel.puzzle.target==[0,1,2]
	check(opened,"existing final registry opens through E")
	if not opened:get_tree().quit(1);return
	check(panel.puzzle.values.is_empty() and not obj.state.dispatch_terminal_verified,"viewing receipts does not sign")
	var art_ok:=true
	for i in 3:
		var picture:TextureRect=panel._tiles.get_child(i).get_child(0).get_child(0)
		art_ok=art_ok and picture.texture==MissionObjective.DISPATCH_TICKET_ART[i]
	check(art_ok,"three actual document images; no stamp grid")
	check(not w._field_record_matches(obj.field_terminal_offer(),[0,2]),"partial submission rejected")
	panel.command("confirm")
	p.global_position=desk+Vector2(120,120);obj.tick(6.1)
	check(obj.stage==1 and obj.state.dispatch_verified and not obj.done and not panel.visible and not p.input_locked,"processing completes away from desk, existing next stage")
	print("DISPATCH_PHYSICAL_RESULT seed=",picked," failures=",failed)
	get_tree().quit(0 if failed==0 else 1)
