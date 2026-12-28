extends Node
## Three representative generated operations, inspect only authored environment.
func _ready()->void:
	var missing:=0
	var count:=0
	var mixed:bool="--mixed" in OS.get_cmdline_user_args()
	for pair in ([[777,1],[22,5],[431,10]] if mixed else [[3,4],[3,2],[1,2]]):
		var plan:=MissionGenerator.generate(int(pair[0]),int(pair[1]))
		for st in plan.stations:
			var site:Dictionary=plan.mission_sites.get(st.index,{})
			count+=1
			if site.is_empty():missing+=1
			elif st.objective.mode=="demolition":
				var roles:Array=site.parts.map(func(part):return str(part.role))
				var valid:bool=site.stage_points.size()==3 and site.parts.any(func(part):return part.role=="depot_archive_annex" and float(part.width)>=180.) and site.parts.any(func(part):return part.role=="depot_receiving_booth" and float(part.width)>=146.) and roles.has("depot_archive_annex") and roles.has("depot_receiving_booth") and site.stage_points[0]==site.stage_points[1] and site.stage_points[0]!=site.stage_points[2]
				if not valid:missing+=1
				print("DEPOT_COVERAGE authored=",valid)
			print("SITE_COVERAGE seed=",pair[0]," level=",pair[1]," mode=",st.objective.mode," present=",not site.is_empty()," parts=",site.get("parts",[]).size())
		if mixed:
			for entry in plan.side_objectives:
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				count+=1
				if site.is_empty():missing+=1
				if str(entry.id)=="side_medical_camp":
					print("MEDICAL_WARD ",site.has("ward_center")," reception=",site.has("reception_center"))
					if not site.has("reception_center") and not site.is_empty():missing+=1
				print("SIDE_SITE_COVERAGE seed=",pair[0]," level=",pair[1]," mode=",entry.id," present=",not site.is_empty()," parts=",site.get("parts",[]).size())

	print("SITE_COVERAGE_RESULT count=",count," missing=",missing)
	get_tree().quit(0 if missing==0 else 1)
