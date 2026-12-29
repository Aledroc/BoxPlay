extends Node
func _ready()->void:run.call_deferred()
func run()->void:
	var plan:=MissionGenerator.generate(777,1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan);add_child(room)
	await get_tree().process_frame
	var count:=0;var new_count:=0;var new_props:=0;var ok:=true;var textures:Dictionary={}
	for node in room._foliage_root.get_children():
		if not node is MultiMeshInstance2D or not str(node.name).begins_with("Foliage_"):continue
		count+=node.multimesh.instance_count
		if not node.texture.resource_path.contains("/variants/"):continue
		textures[node.texture.resource_path]=true;new_count+=node.multimesh.instance_count
		if not str(node.name).begins_with("Foliage_rocky_"):
			ok=ok and node.material is ShaderMaterial
		var key:=str(node.name).trim_prefix("Foliage_")
		var mesh:Dictionary=room._foliage_meshes.get(key,{})
		if mesh.has("shadow"):ok=ok and mesh.shadow.instance_count==node.multimesh.instance_count
	for node in room._props_root.get_children():
		if node is Sprite2D and node.texture and node.texture.resource_path.contains("/variants/"):
			new_props+=1;textures[node.texture.resource_path]=true
	var gate:=-1
	for id in room._foliage_gate_indices:
		if room._foliage_gate_indices[id].keys().any(func(k):return str(k).contains("__")):
			gate=id;break
	if gate>=0:
		room._on_jungle_gate_changed(gate,1,null)
		for key in room._foliage_gate_indices[gate]:
			var first:PackedInt32Array=room._foliage_first_indices[gate].get(key,PackedInt32Array())
			for i in room._foliage_gate_indices[gate][key]:
				ok=ok and room.is_cleared_brush_plant(key,i)==(i in first)
		room._on_jungle_gate_changed(gate,JungleThickets.CUTS_REQUIRED,null)
		for key in room._foliage_gate_indices[gate]:
			for i in room._foliage_gate_indices[gate][key]:ok=ok and room.is_cleared_brush_plant(key,i)
	ok=ok and gate>=0 and count==room.get_foliage_count() and new_count>100 and new_props>1 and textures.size()>=4
	print("FOLIAGE_WORLD count=",count," expected=",room.get_foliage_count()," new_instances=",new_count," new_props=",new_props," kinds=",textures.size()," gate=",gate," ok=",ok)
	get_tree().quit(0 if ok else 1)
