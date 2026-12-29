extends Node
var failures:=0
func ck(ok:bool,msg:String)->void:
	print("R224_BAR ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func button(menu:OysterTavernScene,id:String)->Button:
	for b in menu._drink_box.get_children():
		if str(b.get_meta("drink_id",""))==id:return b
	return null
func run()->void:
	var sd:=get_node("/root/SaveData")
	var old:Dictionary=sd.progress.duplicate(true)
	sd.progress=sd._default_progress()
	var menu:=OysterTavernScene.new();add_child(menu)
	menu.open_drinks("counter","БОЕЦ")
	await get_tree().process_frame
	var first:=button(menu,"salt_lager")
	var locked:=button(menu,"black_tide")
	var sober:=button(menu,"sober_lager")
	ck(not first.disabled and not sober.disabled and locked.disabled and locked.text.contains("РАНГ 25"),"rank-one real menu has marked locked late drink, basic and sober accessible")
	var used:int=sd.get_oyster_mugs_used()
	ck(sd.consume_oyster_beer("black_tide",false)<0 and sd.get_oyster_mugs_used()==used,"direct locked action cannot consume or apply effect")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		var pic:=get_viewport().get_texture().get_image()
		pic.resize(960,roundi(float(pic.get_height())*960./float(pic.get_width())))
		pic.save_jpg("/tmp/r224-bar.jpg",.70)
	ck(sd.consume_oyster_beer("black_tide",false,true)>0,"confirmed squad order can be shared without changing personal rank")
	sd.consume_oyster_beer("sober_lager",false)
	ck(sd.get_oyster_mugs_used()==0,"sober option always available")
	sd.progress.xp=int(ProgressionData.RANK_TABLE[24].xp_required)
	menu.open_drinks("counter","БОЕЦ")
	await get_tree().process_frame
	ck(menu._drink_box.get_children().all(func(b):return not b.disabled) and not locked.text.contains("РАНГ"),"all thirteen drinks selectable at rank 25")
	ck(sd.consume_oyster_beer("black_tide",false)>0,"rank 25 personal order accepted")
	sd.progress=old
	print("R224_BAR_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
