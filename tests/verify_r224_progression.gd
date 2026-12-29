extends Node
var failures:=0
func ck(ok:bool,msg:String)->void:
	print("R224 ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
	await get_tree().process_frame
	var sd:=get_node("/root/SaveData")
	var original:Dictionary=sd.progress.duplicate(true)
	var nm:=get_node("/root/NetworkManager")
	sd.progress=sd._default_progress()
	var all:=true
	var unique:Dictionary={}
	for rank in range(1,26):
		var ids:=ProgressionData.get_unlocks_for_rank(rank)
		all=all and not ids.is_empty() and (rank==1 or ids.size()<=5)
		for id in ids:
			all=all and not unique.has(id) and ProgressionData.get_required_rank_for_item(id)==rank
			unique[id]=rank
		print("R224_RANK ",rank," ",ids)
	for id in WeaponData.get_all_ids():all=all and unique.get(id)==int(WeaponData.get_weapon(id).rank)
	for id in StratagemData.selectable_ids():all=all and unique.get(id)==StratagemData.required_rank(id)
	for d in OysterLoreData.DRINKS:all=all and unique.get("beer:"+str(d.id))==OysterLoreData.required_rank(str(d.id))
	ck(all and unique.size()>55,"every one of 25 levels has real nonduplicate catalog rewards")
	ck(StratagemData.unlocked_selectable(1).size()==4 and not StratagemData.unlocked_at_rank("m67",24) and StratagemData.unlocked_at_rank("m67",25),"starter four and final rank gate")
	ck(not UpgradeManager.can_purchase("m67_recoilless","weapon").ok,"locked weapon cannot buy modification")
	# Show actual notification on earned progress, not fake rank data.
	var notice:=get_node("/root/GameManager/ProgressionNotice")
	notice.queue.clear();notice._current={};notice._last_rank=1;notice._next()
	var result:Dictionary=sd.add_xp(int(ProgressionData.RANK_TABLE[2].xp_required),false)
	ck(result.ranked_up and result.newly_unlocked.size()>0 and notice._card.visible and notice._header.text.contains("РАНГ 02"),"real multi-level XP creates visible queued notification")
	var seen:Dictionary={}
	for item in result.newly_unlocked:seen[item.id]=item.name
	ck(seen.get("m1_carbine","")=="M1 Carbine" and seen.get("beer:ginger_spark","")=="Имбирная искра" and seen.has("signal_decoy"),"exact individual unlock names including drink")
	var idle_count:int=notice.queue.size()
	sd.add_xp(0,false)
	ck(notice.queue.size()==idle_count,"no duplicate notice for unchanged rank")
	for i in 3:await get_tree().process_frame
	ck(notice._card.size.y<=145. and notice._card.size.x<=345.,"notification remains compact without covering gameplay")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		var pic:=get_viewport().get_texture().get_image()
		pic.resize(960,roundi(float(pic.get_height())*960./float(pic.get_width())))
		pic.save_jpg("/tmp/r224-notice.jpg",.70)
	notice.queue.clear();notice._current={};notice._next()
	sd.progress.samples={"dogtag":100,"intel":100,"blackbox":100}
	var purchase:=UpgradeManager.purchase_upgrade("m16a1",false,"weapon")
	ck(purchase.ok and notice._card.visible and notice._header.text.contains("МОДИФИКАЦИЯ") and notice._body.text.contains("M16"),"successful real modification purchase opens notice")
	# Rank 23 migrated from 1.4.15 retains the two late-game weapons and calls.
	notice.queue.clear();notice._current={};notice._next()
	sd.progress=sd._default_progress();sd.progress.version=1;sd.progress.xp=int(ProgressionData.RANK_TABLE[22].xp_required)
	sd._migrate_progression_unlocks()
	var owned:Array=sd.get_unlocked_ids()
	ck(sd.progress.version==sd.PROGRESS_VERSION and sd.is_unlocked("m72_law") and sd.is_unlocked("m67_recoilless") and "m67" in owned and StratagemData.unlocked_at_rank("m67",23,owned),"migration preserves old rank-23 gear")
	var profile:Dictionary=nm.local_operation_profile()
	ck(nm._valid_preparation(["m16a1","pistol","grenade"],["turret_m60","barricade_sandbags","flare","m67"],profile),"actual host accepts migrated stratagem")
	var new_profile:Dictionary=nm._sanitize_operation_profile({"rank":23})
	ck(not nm._valid_preparation(["m16a1","pistol","grenade"],["turret_m60","barricade_sandbags","flare","m67"],new_profile),"new rank-23 profile cannot use rank-25 call")
	sd.progress=original
	print("R224_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
