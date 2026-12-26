extends SceneTree
# Run only with an isolated Documents/profile root as other profile fixtures.
func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	var sd:=root.get_node("SaveData")
	var qa_root:=OS.get_environment("BLACK_LOTUS_QA_PROFILE_ROOT").simplify_path()
	var path:=ProjectSettings.globalize_path(sd.SAVE_PATH).simplify_path()
	if qa_root.is_empty() or not qa_root.is_absolute_path() or not path.begins_with(qa_root+"/"):
		push_error("Use an isolated BLACK_LOTUS_QA_PROFILE_ROOT")
		quit(64)
		return
	sd.progress.erase("oyster_bar")
	assert(sd.get_oyster_available_chapter("counter")==0)
	sd.mark_oyster_chapter_read("counter",1,false)
	assert(sd.get_oyster_available_chapter("counter")==0)
	sd.mark_oyster_chapter_read("counter",0,false)
	assert(sd.get_oyster_available_chapter("counter")==-1)
	assert(sd.get_oyster_available_chapter("mai_lan")==0)
	var buff:String=OysterLoreData.BUFFS[0].id
	for i in range(1,4):assert(sd.consume_oyster_drink(buff,false)==i)
	assert(sd.consume_oyster_drink(buff,false)==-1 and sd.get_oyster_mugs_used()==3)
	assert(not sd.record_oyster_operation_result(false,[1],1,false))
	assert(not sd.record_oyster_operation_result(true,[2],1,false))
	assert(sd.get_oyster_available_chapter("counter")==-1)
	assert(sd.record_oyster_operation_result(true,[1,2],1,false))
	assert(sd.get_oyster_available_chapter("counter")==1)
	assert(sd.get_oyster_mugs_used()==0 and sd.get_oyster_active_buff()=="")
	assert(sd.consume_oyster_drink(buff,false)==1)
	assert(sd.save_data())
	sd.progress.erase("oyster_bar")
	assert(sd.load_data())
	assert(sd.get_oyster_available_chapter("counter")==1)
	assert(sd.get_oyster_available_chapter("mai_lan")==0)
	assert(sd.get_oyster_mugs_used()==1 and sd.get_oyster_active_buff()==buff)
	print("OYSTER_PROFILE_PASS")
	quit()
