extends Node2D
# Live player visual nodes only: no item actions, no target/damage mechanics.
const HEROES:=["chief","deadpool","boxhead","gijoe","bond","swat","bambo","gordon","mando","rambo","robocop","kratos","leon","boykisser"]
const ART:=["m1911","m16a1","uzi"]
var actors:Array[PlayerEntity]=[]
var failures:=0
var max_grip:=0.
var _rows:Array=[]
var _walk_motion:Dictionary={}
var _run_motion:Dictionary={}
var _visual_checks:=0
func _ready()->void:run.call_deferred()
func check(ok:bool,reason:String)->void:
	_visual_checks+=1
	if not ok:
		failures+=1
		if failures<=24:print("POSE_FAIL ",reason)
func run()->void:
	var capture:=OS.get_cmdline_user_args().has("--capture")
	var before:=OS.get_cmdline_user_args().has("--before")
	var cam:=Camera2D.new();cam.position=Vector2(640,360);add_child(cam)
	for i in HEROES.size():
		var p:=preload("res://entities/player.tscn").instantiate() as PlayerEntity
		p.skin_id=HEROES[i];p.use_mouse_aim=false
		p.position=Vector2(205+(i%7)*142,250+floori(i/7.)*250)
		add_child(p);p.set_physics_process(false);p.visual_root.set_process(false)
		var item:=MissionWorld._make_weapon(ART[i%ART.size()])
		if item:p.equip_weapon(item)
		if not item:push_error("Missing visual prop");get_tree().quit(1);return
		p.select_weapon_index(p.weapons.find(item))
		actors.append(p)
		var label:=Label.new();label.text=HEROES[i].to_upper();label.position=p.position+Vector2(-55,18);label.add_theme_font_size_override("font_size",14)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.size=Vector2(110,24);add_child(label)
	var views:=[1,2,6,0,3,4,5,7]
	var poses:=[[false,false,0.],[false,false,128.],[false,true,192.],[true,false,64.]]
	for d in views:
		for stance in poses.size():
			var f:=Vector2.from_angle(float(d)*PI/4.)
			for p in actors:
				var vis=p.visual_root
				var rig=vis._body_rig
				p.facing_direction=f;p.is_crouching=poses[stance][0];p.is_sprinting=poses[stance][1];p.velocity=f*float(poses[stance][2])
				for step in 13:vis._sync_visuals(.035)
				var pose:Dictionary=rig.held_visual_pose()
				if not before:
					var tag:=p.skin_id+" dir="+str(d)+" stance="+str(stance)
					check(rig.is_configured() and rig.part_count()==15 and pose.visible and vis._weapon_sprite.visible,"native rig and art "+tag)
					check(rig._locomotion_mode==["idle","walk","run","crouch"][stance],"actual distinct locomotion "+tag)
					if pose.visible:
						max_grip=maxf(max_grip,float(pose.grip_error))
						check(float(pose.grip_error)<2.5,"two palm contacts "+tag+" error="+str(pose.grip_error))
					for name in rig.ORDER:
						var part:Sprite2D=rig.get_part(name)
						check(part.texture!=null and part.is_visible_in_tree() and part.scale.is_equal_approx(Vector2.ONE/rig._art_density),"whole native limb "+tag+" "+name)
					var torso:int=rig.get_part("torso").z_index
					var head:int=rig.get_part("head").z_index
					var art_z:int=vis._weapon_sprite.z_index
					for side in ["left","right"]:
						var hand:int=rig.get_part("hand_"+side).z_index
						var forearm:int=rig.get_part("forearm_"+side).z_index
						check(hand<head and (hand<torso and art_z<torso if f.y<-.50 else hand>art_z and forearm>=torso),"functional layer order "+tag+" "+side)
			# One controlled motion cycle: real foot-art travel in the same
			# two front/three-quarter views, not merely a run mode flag.
			if d in [1,2] and stance in [1,2]:
				var ranges:Dictionary={}
				for p in actors:ranges[p.skin_id]=[INF,-INF,INF,-INF]
				for sample in 12:
					for p in actors:
						p.visual_root._sync_visuals(.04)
						var rig=p.visual_root._body_rig
						var left:Vector2=rig._foot_contacts.get("left",p.global_position)-p.position
						var row:Array=ranges[p.skin_id]
						row[0]=minf(row[0],left.x);row[1]=maxf(row[1],left.x);row[2]=minf(row[2],left.y);row[3]=maxf(row[3],left.y)
					if capture and d==1 and not before:
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png("/tmp/lotus-hero-matrix/gait_%d_%02d.png"%[stance,sample])
				for p in actors:
					var row:Array=ranges[p.skin_id];var distance:=Vector2(row[1]-row[0],row[3]-row[2]).length()
					var key:=p.skin_id+":"+str(d)
					if stance==1:_walk_motion[key]=distance
					else:
						_run_motion[key]=distance
						check(distance>float(_walk_motion.get(key,0.))*1.08,"visible stride exceeds walk "+key+" run="+str(distance)+" walk="+str(_walk_motion.get(key,0.)))
			if capture and d in [1,2,6,0] and stance in [0,2]:
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var tag:="before" if before else "after"
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-hero-matrix/%s_%d_%d.png"%[tag,d,stance])
	print("HERO_VISUAL_MATRIX heroes=",actors.size()," checks=",_visual_checks," max_grip=",max_grip," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
