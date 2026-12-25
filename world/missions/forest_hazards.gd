class_name ForestHazards
extends Node2D

# Digital environmental events. They only run in interior forest near live
# brush and never on the protected roads, river crossings, or the lobby.
const BITE_CHECK_DISTANCE:=105.0
const BITE_PROBABILITY:=.026
const BITE_COOLDOWN:=42.0
const POISON_TIME:=3.5
var room:MissionStripRoom
var forest:JungleThickets
var seed_value:int
var traps:Array[Dictionary]=[]
var _by_player:Dictionary={}
var _trap_bits:=PackedByteArray()
var _tick:=0.0

func configure(owner_room:MissionStripRoom,thickets:JungleThickets,loose:Array,seed_id:int)->void:
	room=owner_room;forest=thickets;seed_value=seed_id
	var rng:=RandomNumberGenerator.new();rng.seed=seed_id^0x26DA4B
	var candidates:Array[Vector2]=[]
	for brush in loose:
		var p:Vector2=brush.center
		if minf(minf(p.x,p.y),minf(4800.-p.x,4800.-p.y))<300.:continue
		if room.get_biome_at(room.to_global(p))!="jungle" or room.footstep_surface_at(room.to_global(p))!="grass":continue
		candidates.append(p)
	for i in range(candidates.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var t:Vector2=candidates[i];candidates[i]=candidates[j];candidates[j]=t
	for pos in candidates:
		var near_existing:=false
		for trap in traps:
			if Vector2(trap.pos).distance_squared_to(pos)<240.*240.:near_existing=true;break
		if near_existing:continue
		# An abstract foliage hazard marker with a revealed warning icon;
		# no real-world trap construction or operating mechanism.
		var spr:=Sprite2D.new();spr.texture=load("res://assets/missions/hazards/forest_floor_hazard.svg") as Texture2D
		spr.position=pos;spr.scale=Vector2.ONE*(36./maxf(1.,spr.texture.get_width()));spr.modulate=Color(.73,.65,.43,.85);spr.z_index=-3;add_child(spr)
		var icon:=Label.new();icon.text="!";icon.add_theme_font_size_override("font_size",20);icon.add_theme_color_override("font_color",Color("#e9c777"));icon.add_theme_color_override("font_outline_color",Color("#28251a"));icon.add_theme_constant_override("outline_size",4)
		icon.position=pos+Vector2(-5,-33);icon.visible=false;icon.z_index=9;add_child(icon)
		traps.append({"pos":pos,"node":spr,"icon":icon,"triggered":false})
		if traps.size()>=rng.randi_range(8,11):break

func _is_authority()->bool:
	var nm:=get_node_or_null("/root/NetworkManager")
	return not (nm and nm.is_network_active() and nm.is_client())

func eligible(actor:PlayerEntity)->bool:
	if not is_instance_valid(actor) or actor.is_dead or actor.is_network_puppet:return false
	var p:=room.to_local(actor.global_position)
	if not Rect2(175,175,4450,4450).has_point(p):return false
	return room.get_biome_at(actor.global_position)=="jungle" and room.footstep_surface_at(actor.global_position)=="grass" and forest.has_live_brush_near(p,48.)

func _state(actor:PlayerEntity)->Dictionary:
	var id:int=actor.player_index
	if not _by_player.has(id):
		var rng:=RandomNumberGenerator.new();rng.seed=seed_value^(id*0x3E12F)
		_by_player[id]={"rng":rng,"distance":0.,"last":actor.global_position,"cooldown":0.}
	return _by_player[id]

func consider_bite(actor:PlayerEntity,distance:float,delta:float)->bool:
	if not _is_authority():return false
	var state:=_state(actor)
	state.cooldown=maxf(0.,float(state.cooldown)-delta)
	if not eligible(actor) or actor.velocity.length()<16. or actor.is_poisoned():
		state.distance=0.;return false
	state.distance=float(state.distance)+clampf(distance,0.,180.)
	if state.cooldown>0. or state.distance<BITE_CHECK_DISTANCE:return false
	state.distance=0.
	var rng:RandomNumberGenerator=state.rng
	if rng.randf()>=BITE_PROBABILITY:return false
	state.cooldown=BITE_COOLDOWN
	actor.apply_status(DamageSystem.STATUS_POISON,POISON_TIME)
	actor.show_forest_hazard_notice("УКУС ЗМЕИ · ЯД",Color("#d2da84"))
	actor.play_action_sound("brush/leaves_1.ogg",230.,.37)
	return true

func _trigger_trap(index:int,actor:PlayerEntity=null)->void:
	if index<0 or index>=traps.size() or bool(traps[index].triggered):return
	var trap:Dictionary=traps[index];trap.triggered=true
	trap.node.modulate=Color(.48,.44,.28,.50);trap.icon.visible=false
	var byte_index:=index>>3
	if byte_index>=_trap_bits.size():_trap_bits.resize(byte_index+1)
	_trap_bits[byte_index]=int(_trap_bits[byte_index])|(1<<(index&7))
	if is_instance_valid(actor):
		actor.apply_status(DamageSystem.STATUS_SLOW,3.)
		actor.take_damage(7.,null,Vector2.ZERO,"forest_hazard")
		actor.show_forest_hazard_notice("ЛЕСНАЯ ЛОВУШКА",Color("#e2c47e"))
		actor.play_action_sound("brush/leaves_2.ogg",260.,.70)

func progress_packet()->PackedByteArray:return _trap_bits
func apply_packet(packet:PackedByteArray)->void:
	for i in packet.size():
		for bit in 8:
			if int(packet[i])&(1<<bit):_trigger_trap(i*8+bit)

func _physics_process(delta:float)->void:
	_tick+=delta
	if _tick<.24:return
	var elapsed:=_tick;_tick=0.
	var nearby:Array[PlayerEntity]=[]
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerEntity and not p.is_dead and Rect2(0,0,4800,4800).has_point(room.to_local(p.global_position)):nearby.append(p)
		if p is PlayerEntity and not p.is_network_puppet and not p.is_dead and _is_authority() and Rect2(0,0,4800,4800).has_point(room.to_local(p.global_position)):
			var state:=_state(p);var distance:float=Vector2(state.last).distance_to(p.global_position);state.last=p.global_position
			consider_bite(p,distance,elapsed)
	for i in traps.size():
		var trap:Dictionary=traps[i]
		if trap.triggered:continue
		var revealed:=false
		for p in nearby:
			var distance:=room.to_local(p.global_position).distance_to(trap.pos)
			if distance<108.:revealed=true
			if distance<17. and _is_authority() and not p.is_network_puppet:_trigger_trap(i,p);break
		trap.icon.visible=revealed and not trap.triggered
