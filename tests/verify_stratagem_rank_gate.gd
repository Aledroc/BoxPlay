extends Node
var failures:=0
const SUPPORT=preload("res://scripts/squad_preparation.gd")
func check(ok:bool,label:String)->void:
	print("STRATAGEM_RANK ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames()->void:
	for i in 12:await get_tree().process_frame
func check_rows(list:Control)->bool:
	var locked:=false
	for entry in list.get_children():
		if not entry is Button:continue
		if entry.text.contains("ОБЩИЙ"):continue
		if entry.text.begins_with("🔒"):locked=true
		elif locked:return false
	return locked
func run()->void:
	var sd:=get_node("/root/SaveData")
	var backup:Dictionary=sd.progress.duplicate(true)
	sd.progress=sd._default_progress()
	var screen:=preload("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen
	add_child(screen)
	screen.open_loadout({1:{"name":"QA","rank":1,"ready":false}},1)
	await frames()
	check(screen.current_stratagems.size()==4 and screen.current_stratagems.all(func(id):return StratagemData.unlocked_at_rank(id,1)),"all four starter slots accessible")
	screen._open_stratagem(0);await frames()
	screen._inspect("b52");await frames()
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-stratagem-ranks.png")
	check(screen._drawer_pick.disabled and screen._drawer_buy.disabled and check_rows(screen._drawer_list),"locked rank visible, buy/select disabled, available first")
	var saved:=screen.current_stratagems.duplicate()
	screen.set_stratagem(0,"b52");check(screen.current_stratagems==saved,"cannot select locked call through state method")
	screen._open_weapon(0);await frames()
	check(check_rows(screen._drawer_list),"weapon available items above locked")
	screen._open_support();await frames();screen._inspect("logistics")
	check(screen._drawer_pick.disabled and not screen.set_support("logistics"),"locked team preparation cannot be selected")
	var nm:=get_node("/root/NetworkManager")
	var profile:Dictionary=nm.local_operation_profile()
	check(nm._valid_preparation(["shotgun","pistol","grenade"],screen.current_stratagems,profile),"starter manifest accepted")
	check(not nm._valid_preparation(["shotgun","pistol","grenade"],["b52","turret_m60","flare","artillery_105"],profile),"host rejects locked manifest")
	check(not nm._valid_preparation(["shotgun","pistol","grenade"],["resupply","turret_m60","flare","artillery_105"],profile),"host rejects general call occupying slot")
	nm.operation_preparing=true
	nm._issue_random_loadout(1,profile,1)
	check(nm._valid_preparation(nm.operation_loadouts[1],nm.operation_stratagems[1],nm.operation_profiles[1]),"RANDOM only unlocked choices")
	nm.operation_preparing=false
	var normalized:=StratagemData.normalize_selection(["b52","flare","m67","barricade_sandbags"],1)
	check(normalized.size()==4 and normalized[1]=="flare" and normalized[3]=="barricade_sandbags" and normalized.all(func(id):return StratagemData.unlocked_at_rank(id,1)),"old preset keeps available slots and substitutes locked")
	sd.add_xp(int(ProgressionData.get_rank_entry(4).xp_required),false)
	screen._open_stratagem(0);await frames();screen._inspect("jeep_m151")
	check(not screen._drawer_pick.disabled and StratagemData.required_rank("jeep_m151")==4 and "jeep_m151" in ProgressionData.get_unlocks_up_to_rank(4),"level up unlocks actual call")
	check(screen.set_support("logistics") and "logistics" in ProgressionData.get_unlocks_up_to_rank(4),"team preparation opens by rank")
	var result:=UpgradeManager.can_purchase("b52","stratagem")
	check(not result.ok and str(result.reason).contains("РАНГ"),"purchase API refuses locked upgrade")
	sd.progress=backup
	print("STRATAGEM_RANK_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
