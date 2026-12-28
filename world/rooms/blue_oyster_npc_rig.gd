extends "res://assets/characters/hero_reference_rig.gd"
# Social-room characters have their own original modular art and identities.
# They use the existing visual joint layout without entering the selectable
# heroes/enemies, shared catalog, gameplay equipment or damage systems.
const SOCIAL_RIGS := "res://assets/lobby/blue_oyster_npcs/rigs.json"
static var _social_index:Dictionary={}

func configure_social(skin:String)->bool:
	if _social_index.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(SOCIAL_RIGS))
		if parsed is Dictionary:_social_index=parsed.get("skins",{})
		var camp:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/camp_npcs/rigs.json"))
		if camp is Dictionary:_social_index.merge(camp.get("skins",{}),false)
	if not _social_index.has(skin):return false
	if _hero_layout.is_empty():
		var shared:Variant=JSON.parse_string(FileAccess.get_file_as_string(HERO_LAYOUT_PATH))
		if shared is Dictionary:_hero_layout=shared
	if _hero_layout.is_empty():return false
	_uses_shared_layout=true
	_pose_initialized=false
	_skin=skin;_skin_data=_social_index[skin]
	_art_density=float(_skin_data.get("pixel_scale",2.))
	# Social atlases use the same 2x art-pixel density as the hero rig.
	# Pose updates restore this cached scale; without it, all body pieces
	# doubled on the first update and swallowed their neighboring joints.
	_inv_art_density=Vector2.ONE/_art_density
	_body_width=float(_skin_data.get("body_width",80))
	_ground_vec=_vec(_skin_data.get("ground",[0,0]))
	_atlas=load(str(_skin_data["atlas"])) as Texture2D
	if not _atlas:return false
	_sprite_scale=_vec(_hero_layout["render_scale"])
	_sprite_offset=_vec(_hero_layout["render_offset"])
	_build_bones()
	_skeleton.scale=_sprite_scale
	_skeleton.position=_sprite_offset*_sprite_scale
	_allow_held_visual=false
	_direction=-1
	_set_direction(2)
	visible=true
	return true

# Social art seam only. Within each chain the forearm shares or follows
# the upper sleeve layer, never the other arm or torso's front/back layer.
func fix_elbow_layers()->void:
	for limb in ["left","right"]:
		var upper:=get_part("upper_arm_"+limb)
		var fore:=get_part("forearm_"+limb)
		if is_instance_valid(upper) and is_instance_valid(fore) and upper.z_index>fore.z_index:
			upper.z_index=fore.z_index
