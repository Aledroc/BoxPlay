extends Node2D
# Sample actual opaque atlas pixels in world space against every overlying
# body sprite, not just node visibility. No gameplay or damage changes.
const HEROES:=["chief","deadpool","boxhead","gijoe","bond","swat","bambo","gordon","mando","rambo","robocop","kratos","leon","boykisser"]
const PARTS:=["torso","pelvis","thigh_left","shin_left","foot_left","thigh_right","shin_right","foot_right"]
var images:Dictionary={}
var samples:Dictionary={}
var worst:Dictionary={}
var bad:Dictionary={}
var count:=0
var _last_occluders:Dictionary={}
func _ready()->void:run.call_deferred()
func img(s:Sprite2D)->Image:
	var id:=s.texture.get_instance_id()
	if not images.has(id):images[id]=s.texture.get_image()
	return images[id]
func mask(s:Sprite2D)->PackedVector2Array:
	var id:=s.texture.get_instance_id()
	if not samples.has(id):
		var im:=img(s);var pts:=PackedVector2Array()
		for y in range(1,im.get_height(),4):
			for x in range(1,im.get_width(),4):
				if im.get_pixel(x,y).a>.6:pts.append(Vector2(x+.5,y+.5))
		samples[id]=pts
	return samples[id]
func fraction(rig:Node2D,part:String)->float:
	var foot:Sprite2D=rig.get_part(part)
	var pts:=mask(foot)
	if pts.is_empty() or not foot.is_visible_in_tree():return 0.
	var trans:=foot.global_transform
	var offset:=foot.get_rect().position
	var occluders:Array=[]
	for name in PARTS:
		if name==part:continue
		var s:Sprite2D=rig.get_part(name)
		if not s.is_visible_in_tree() or s.z_index<foot.z_index or (s.z_index==foot.z_index and PARTS.find(name)<PARTS.find(part)):continue
		occluders.append([s.global_transform.affine_inverse()*trans,s.get_rect().position,img(s),name])
	var seen:=0
	_last_occluders.clear()
	for pt in pts:
		var covered:=false
		for occ in occluders:
			var loc:Vector2=occ[0]*(pt+offset)-occ[1]
			var im:Image=occ[2]
			if loc.x>=0 and loc.y>=0 and loc.x<im.get_width() and loc.y<im.get_height() and im.get_pixel(int(loc.x),int(loc.y)).a>.65:
				covered=true;_last_occluders[occ[3]]=int(_last_occluders.get(occ[3],0))+1;break
		if not covered:seen+=1
	return float(seen)/pts.size()
func run()->void:
	var actor:=preload("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.skin_id="boxhead";actor.use_mouse_aim=false;actor.position=Vector2(640,370);add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
	var p=actor.visual_root
	var cam:=Camera2D.new();cam.position=Vector2(640,360);cam.zoom=Vector2(5,5);add_child(cam)
	var item:=MissionWorld._make_weapon("m1911");actor.equip_weapon(item);actor.select_weapon_index(actor.weapons.find(item))
	var capture:=OS.get_cmdline_user_args().has("--capture")
	var prefix:="before" if OS.get_cmdline_user_args().has("--before") else "after"
	var recorded:Dictionary={}
	for hero in (["leon","boxhead","chief"] if OS.get_cmdline_user_args().has("--quick") else HEROES):
		actor.skin_id=hero
		for d in range(8):
			var facing:=Vector2.from_angle(d*PI/4.)
			for mode in ["idle","walk","run","crouch","strafe","backpedal","turn"]:
				actor.facing_direction=facing;actor.is_crouching=mode=="crouch";actor.is_sprinting=mode=="run"
				var velocity:=facing*(0. if mode=="idle" else 64. if mode=="crouch" else 192. if mode=="run" else 128.)
				if mode=="strafe":velocity=velocity.rotated(PI*.5)
				if mode=="backpedal":velocity=-velocity
				actor.velocity=velocity
				var rig:Node2D=p._body_rig
				for n in 10:p._sync_visuals(.035)
				for n in (1 if mode=="idle" else 16):
					if mode=="turn":actor.facing_direction=Vector2.from_angle((d+float(n)/4.)*PI/4.)
					p._sync_visuals(.035)
					var view:int=rig._direction
					for side in ["left","right"]:
						var part:String="foot_"+side;var ratio:=fraction(rig,part);count+=1
						var k:String=str(view)+"/"+mode
						if not worst.has(k) or ratio<worst[k][0]:worst[k]=[ratio,hero,d,n,side,_last_occluders.duplicate()]
						if ratio<.25:
							bad[k]=int(bad.get(k,0))+1
						if capture and hero=="leon" and mode=="run" and n==10 and not recorded.has(k):
							recorded[k]=true
							await get_tree().process_frame;await RenderingServer.frame_post_draw
							get_viewport().get_texture().get_image().save_png("/tmp/bl-boot/%s_%s_%s.png"%[prefix,str(view),mode])
	print("BOOT_VISIBILITY count=",count," bad=",bad)
	for k in worst:print("BOOT_MIN ",k," ",worst[k])
	get_tree().quit(0 if bad.is_empty() else 1)
