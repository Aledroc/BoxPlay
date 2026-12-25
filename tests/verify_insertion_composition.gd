extends Node
## A deterministic *presentation* test with the real mission and skin rigs;
## an in-process roster, not a substitute for a network test.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const ROPE:=preload("res://world/missions/insertion_rope.gd")
const SKINS:=["boykisser","gordon","swat","bambo"]
var failure:=PackedStringArray()
var emitted:=0
var record:FileAccess
var dir:=0
var count:=1
var sample_stride:=3
func _ready()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	if not ok and not failure.has(what):failure.append(what)
func run()->void:
	var native_dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sample-stride="):sample_stride=clampi(arg.get_slice("=",1).to_int(),1,12)
		if arg.begins_with("--riders="):count=clampi(arg.get_slice("=",1).to_int(),1,4)
		if arg.begins_with("--heading="):dir=posmod(arg.get_slice("=",1).to_int(),8)
		if arg.begins_with("--out="):record=FileAccess.open(arg.trim_prefix("--out="),FileAccess.WRITE)
		if arg.begins_with("--native-dir="):native_dir=arg.trim_prefix("--native-dir=")
	var w:MissionWorld=WORLD.instantiate()
	w.mission_seed=dir+400
	get_tree().root.add_child(w)
	for i in count:
		var p:PlayerEntity=w._spawn_player_for_slot(i+1)
		p.skin_id=SKINS[i]
	# Advance only the production opening, never the combat/AI loop.
	w.process_mode=Node.PROCESS_MODE_DISABLED
	get_node("/root/SoundManager").music_active=false
	get_node("/root/SoundManager").sound_played.connect(func(id,_pos):if id=="airlift/rope_slide.ogg":emitted+=1)
	w._start_intro()
	check(w._intro_heading==dir,"seed selected actual requested view")
	var mask:=0
	var max_grip_error:=0.
	var max_step:=0.
	var min_glove_separation:=INF
	var max_low_grip_error:=0.
	var previous:Dictionary={}
	var settling:=0
	var bent_mask:=0
	var compression_mask:=0
	var max_compression:=0.
	var max_sole_error:=0.
	var rotor=w._heli.get_node("IllustratedRotor")
	var previous_angle:float=rotor.angle
	var t:=0.
	while w.phase=="landing" and t<8.:
		var dt:=1./48.
		w._tick_landing(dt)
		t+=dt
		if w.phase!="landing":break
		rotor._process(dt)
		w._update_camera(dt,true)
		var frames:=[]
		var actors:=[]
		for p in w.players:
			p.visual_root._process(dt)
			var slot:int=p.player_index
			var line=w._intro_ropes[slot]
			line._process(dt)
			var rig=p.visual_root._body_rig
			check(rig.is_configured(),"configured "+p.skin_id)
			if p.visible and p.airlift_active:
				mask|=1<<(slot-1)
				if rig._insertion_slide>.24 and rig._insertion_slide<.65:
					var near:="left" if p.facing_direction.x>=0. else "right"
					if absf((rig._bones["shin_"+near] as Bone2D).rotation)>1.65:bent_mask|=1<<(slot-1)
				check(line.visible and line.points.size()==9,"rope paid out before appearance")
				var hand:=p.visual_root.to_global(rig.hand_anchor(p.facing_direction))
				if line.points.size()==9:
					max_grip_error=maxf(max_grip_error,hand.distance_to(line.to_global(line.points[4])))
					var grips:PackedVector2Array=rig.insertion_grips_world(p.facing_direction)
					max_low_grip_error=maxf(max_low_grip_error,grips[1].distance_to(line.to_global(line.points[5])))
					min_glove_separation=minf(min_glove_separation,grips[1].y-grips[0].y)
				var foot_origin:Vector2=p.visual_root.global_position
				if previous.has(slot):max_step=maxf(max_step,foot_origin.distance_to(previous[slot]))
				previous[slot]=foot_origin
				for key in rig._parts:
					var item:Sprite2D=rig._parts[key]
					var z:=p.z_index+item.z_index
					check(item.visible and item.texture!=null,"missing "+key)
					if key.begins_with("upper_arm") or key.begins_with("forearm") or key.begins_with("hand"):
						check(z>line.z_index,"strand paints over an arm or glove: "+key)
					else:check(z<line.z_index,"strand disappears under body: "+key)
					check(z>ROPE.CABIN_Z if slot<=2 else z<ROPE.CABIN_Z,"skin splits across cabin")
			if not p.airlift_active and line.visible:settling+=1
			if not p.airlift_active and rig._insertion_contact>=.09 and rig._insertion_contact<=.17:
				var torso:=rig._bones["torso"] as Bone2D
				var sink:float=rig._skeleton.to_global(torso.position).y-rig._skeleton.to_global(rig._bases["torso"]).y
				max_compression=maxf(max_compression,sink)
				if sink>3.:compression_mask|=1<<(slot-1)
				for limb in ["left","right"]:
					var ankle:Bone2D=rig._bones["foot_"+limb]
					var base:Vector2=rig._bases["torso"]+rig._bases["thigh_"+limb]+rig._bases["shin_"+limb]+rig._bases["foot_"+limb]
					max_sole_error=maxf(max_sole_error,ankle.global_position.distance_to(rig._skeleton.to_global(base)))
			if record and int(round(t*48))%sample_stride==0:
				if line.visible:
					var pts:=[]
					for q in line.points:pts.append(v(line.to_global(q)-w.landing_pos))
					frames.append({"type":"rope","pts":pts,"z":line.z_index})
				if p.visible:
					actors.append({"slot":slot,"root":v(p.visual_root.global_position-w.landing_pos),"contact":not p.airlift_active})
					# Enumerate actual visible art and socket/hidden-surface children
					# from the pose Godot just evaluated (not a pre-drawn mannequin).
					for node in rig.find_children("*","Sprite2D",true,false):
						var item:=node as Sprite2D
						if item.texture and item.is_visible_in_tree():frames.append(sprite_data(item,w.landing_pos))
		if record and int(round(t*48))%sample_stride==0:
			frames.append(sprite_data(w._heli,w.landing_pos))
			frames.append({"type":"rotor","angle":rotor.angle,"xform":matrix(rotor.global_transform,w.landing_pos),"z":ROPE.ROTOR_Z})
			record.store_line(JSON.stringify({"t":t,"bars":w._intro_weight,"items":frames,"actors":actors}))
		if not native_dir.is_empty() and int(round(t*48))%sample_stride==0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(native_dir+"/f-%03d.png"%roundi(t*48))
	check(mask==(1<<count)-1,"all assigned riders became visible")
	check(emitted==count,"one rope recording per rider")
	check(max_grip_error<.1,"strand missed raised glove")
	check(max_low_grip_error<.1,"strand missed lower glove")
	check(min_glove_separation>3.,"contacting palms merge into one glove")
	check(max_step<8.0,"uneven descent step >8 px per 1/48 second")
	check(bent_mask==mask,"raised knee is visibly different from standing on each rider")
	check(compression_mask==mask and max_compression>3.,"each rider compresses at contact")
	check(max_sole_error<.35,"planted soles drift during the landing compression")
	check(settling>0,"rope must linger and retract beyond contact")
	check(rotor.angle!=previous_angle,"rotor frozen")
	check(w.phase=="station" and not is_instance_valid(w._intro_bars),"cleanup/phase")
	if record:record.close()
	print("COMPOSITION riders=%d heading=%d events=%d top_grip_px=%.4f lower_grip_px=%.4f separation_px=%.2f max_step_px=%.3f compression_px=%.2f sole_error_px=%.3f errors=%s"%[count,dir,emitted,max_grip_error,max_low_grip_error,min_glove_separation,max_step,max_compression,max_sole_error,str(failure)])
	w.queue_free()
	get_tree().quit(0 if failure.is_empty() else 1)

func v(p:Vector2)->Array:return [snappedf(p.x,.001),snappedf(p.y,.001)]
func matrix(tf:Transform2D,origin:Vector2)->Array:
	return [tf.x.x,tf.x.y,tf.y.x,tf.y.y,tf.origin.x-origin.x,tf.origin.y-origin.y]
func sprite_data(s:Sprite2D,origin:Vector2)->Dictionary:
	var tex:=s.texture
	var rect:=Rect2(Vector2.ZERO,tex.get_size())
	if tex is AtlasTexture:
		rect=tex.region;tex=tex.atlas
	var z:=s.z_index
	var ancestor:=s.get_parent() as CanvasItem
	while ancestor:
		z+=ancestor.z_index
		if not ancestor.z_as_relative:break
		ancestor=ancestor.get_parent() as CanvasItem
	return {"type":"art","path":tex.resource_path,"crop":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"xform":matrix(s.global_transform,origin),"offset":v(s.get_rect().position),"size":v(s.get_rect().size),"flip":s.flip_h,"tint":s.modulate.to_html(),"z":z}
