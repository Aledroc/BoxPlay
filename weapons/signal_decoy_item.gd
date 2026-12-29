extends WeaponBase
## Entirely fictional, non-damaging utility item. Never creates a combat
## projectile: the existing G-card hands a virtual point to a field effect.
func _init()->void:
 weapon_id="signal_decoy";weapon_name="Шумовая граната «Эхо»";weapon_category="grenade"
 damage=0.;damage_type="utility";is_auto=false;max_ammo=3;ammo=3;range_px=280.
 data_applied=true;projectile_scene=null
func fire(_from_pos:Vector2,_direction:Vector2)->bool:return false
func deploy_signal(world:MissionWorld,actor:PlayerEntity,point:Variant)->bool:
 if not is_instance_valid(world) or world._is_lan_client() or not is_instance_valid(world.field_devices) or ammo<=0 or cooldown_timer>0.:return false
 var at:Vector2=actor.global_position+actor.facing_direction.normalized()*range_px*.6
 if point is Vector2 and point.is_finite():at=actor.global_position+(point-actor.global_position).limit_length(range_px)
 if world.field_devices.launch_signal_decoy(at,actor.player_index,game_effect_time_mult)<=0:return false
 ammo-=1;ammo_changed.emit(ammo,max_ammo);cooldown_timer=.5;set_physics_process(true)
 actor.play_action_sound("CLICK.wav",240.,.5)
 return true
