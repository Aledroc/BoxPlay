extends Node
const LOBBY=preload("res://world/lobby_world.gd")
func ids(plan:Dictionary)->Array:
	var result:Array=[]
	for s in plan.get("stations",[]):
		var slot:Array[String]=[]
		for m in s.get("modifiers",[]):slot.append(str(m.get("id","")))
		result.append(slot)
	return result
func expected_titles(plan:Dictionary)->Array:
	var result:Array[String]=[]
	for s in plan.get("stations",[]):
		for m in s.get("modifiers",[]):
			var title:=str(m.get("title",""))
			if not title.is_empty() and not result.has(title):result.append(title)
	return result
func briefings(plan:Dictionary)->Array:
	var result:Array=[]
	for st in plan.get("stations",[]):
		var objective:Dictionary=st.get("objective",{})
		result.append([str(st.get("codename","")),str(objective.get("id","")),str(objective.get("title","")),str(objective.get("mode",""))])
	return result
func fingerprint(plan:Dictionary)->String:
	var fields:Array=[]
	for key in ["seed","difficulty","is_night","sector_id","landing_pos","extract_pos","stations","side_objectives","trails","props","obstacles","chunk_colliders","trophies","rivers","ponds","jungle_massifs","rice_paddies","marsh_districts","rocky_districts","shore_margins","plateaus"]:
		fields.append(plan.get(key))
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(fields));return h.finish().hex_encode()
func _ready()->void:
	_run.call_deferred()
func _run()->void:
	var rows:Array=[];var mismatch:=0
	var lobby:Node=LOBBY.new()
	for pair in [[13,4],[22,4],[777,2]]:
		var seed_value:int=pair[0];var diff:int=pair[1]
		var start:=Time.get_ticks_usec();var summary:=MissionGenerator.generate_summary(seed_value,diff);var sum_ms:=float(Time.get_ticks_usec()-start)/1000.0
		start=Time.get_ticks_usec();var full:=MissionGenerator.generate(seed_value,diff);var full_ms:=float(Time.get_ticks_usec()-start)/1000.0
		var si:=ids(summary);var fi:=ids(full);var card:Array=lobby._collect_modifier_titles(summary);var actual:Array=lobby._collect_modifier_titles(full)
		var same:bool=summary.name==full.name and summary.station_count==full.station_count and summary.is_night==full.is_night and si==fi and card==actual and card==expected_titles(summary) and actual==expected_titles(full) and briefings(summary)==briefings(full) and summary.side_objective_count==full.side_objective_count and summary.sector_id==full.sector_id
		if not same:mismatch+=1
		var row={"seed":seed_value,"difficulty":diff,"summary_name":summary.name,"full_name":full.name,"summary_count":summary.station_count,"full_count":full.station_count,"night":full.is_night,"summary_ids":si,"full_ids":fi,"card_titles":card,"full_titles":actual,"layout":fingerprint(full),"summary_ms":sum_ms,"full_ms":full_ms,"same":same}
		print("PARITY ",JSON.stringify(row));rows.append(row)
	lobby.free()
	print("PARITY_RESULT mismatch=",mismatch," rows=",rows.size())
	get_tree().quit(1 if mismatch else 0)
