extends RefCounted
## Earned conditional perks for the fictional 2D game. Snapshot at launch;
## credit only authoritative positive HP loss, never cosmetic contact events.
const PERKS=["m1_carbine_b3","m3_a3","m21_b2","xm177_b3","ak47_b1","m3_b2","m1_carbine_a2","xm177_a2"]
const CLOSE_M3:=64.0
const CLOSE_XM:=110.0
const DISTANT_M21:=200.0
const STUN_TIME:=0.8
const MAX_TRACKED_TARGETS:=256
const LEDGER_KEY:=&"game_conditional_hit_ledger"

static func attach(item:Variant,action:Variant)->void:
	var actor:Variant=item.weapon_owner
	if not actor is PlayerEntity or actor.is_dead:return
	if item.branch_perk_ids.is_empty():return
	var earned:Array=[]
	for perk in PERKS:
		if perk in item.branch_perk_ids:earned.append(perk)
	if earned.is_empty():return
	var launch_point:Vector2=action.global_position
	var item_ref:WeakRef=weakref(item)
	var actor_ref:WeakRef=weakref(actor)
	action.game_perk_resolved=func(target:CreatureBase,hp_before:float):
		var live_item:Variant=item_ref.get_ref()
		var live_actor:Variant=actor_ref.get_ref()
		if not is_instance_valid(live_item) or not is_instance_valid(live_actor):return
		if live_item.weapon_owner!=live_actor or live_actor.is_dead:return
		_resolved(live_item,live_actor,target,hp_before,earned,launch_point)

static func _ordinary(target:CreatureBase)->bool:
	if target.monster_id!="zombie" or target.is_elite:return false
	return not target is ZombieEntity or (target as ZombieEntity).zombie_variant=="normal"

static func _special_infected(target:CreatureBase)->bool:
	return not target.monster_id.is_empty() and not target.monster_id.begins_with("sov_") and not target.monster_id.begins_with("vn_") and not _ordinary(target)

static func _count_hit(item:Variant,actor:PlayerEntity,target:CreatureBase)->int:
	var ledger:Dictionary=item.get_meta(LEDGER_KEY,{})
	var key:=target.get_instance_id()
	var entry:Dictionary=ledger.get(key,{})
	var previous:WeakRef=entry.get("ref")
	var previous_actor:WeakRef=entry.get("actor")
	var count:=0
	if previous!=null and previous.get_ref()==target and previous_actor!=null and previous_actor.get_ref()==actor:
		count=int(entry.get("count",0))
	if not ledger.has(key) and ledger.size()>=MAX_TRACKED_TARGETS:
		var stale:Array=[]
		for old_key in ledger:
			var old_ref:WeakRef=ledger[old_key]["ref"]
			if not is_instance_valid(old_ref.get_ref()):stale.append(old_key)
		for old_key in stale:ledger.erase(old_key)
		# Capacity is a memory guard, not a global count of dead bodies.
		if ledger.size()>=MAX_TRACKED_TARGETS:ledger.erase(ledger.keys()[0])
	count+=1
	if target.is_dead:
		ledger.erase(key)
	else:
		ledger[key]={"ref":weakref(target),"actor":weakref(actor),"count":count}
	item.set_meta(LEDGER_KEY,ledger)
	return count

static func _credit_loaded(item:Variant,amount:int)->int:
	if item.mag_size<=0 or amount<=0:return 0
	# A pending automatic/manual reload will fill this magazine anyway.
	# Leave its reserve bookkeeping and animation intact; no extra reserve.
	if item.is_reloading:return 0
	var old:int=item.mag_ammo
	item.mag_ammo=clampi(old+amount,0,item.mag_size)
	if item.mag_count>=0:item.ammo=item.mag_ammo+maxi(0,item.magazines_left)*item.mag_size
	if item.mag_ammo!=old:
		item.ammo_changed.emit(item.ammo,item.max_ammo)
		item.mag_changed.emit(item.mag_ammo,item.mag_size,item.magazines_left)
	return item.mag_ammo-old

static func _resolved(item:Variant,actor:PlayerEntity,target:CreatureBase,hp_before:float,earned:Array,launch_point:Vector2)->void:
	if not is_instance_valid(target) or not target.is_in_group("enemies"):return
	if target==actor or bool(target.get_meta("network_visual_puppet",false)):return
	if hp_before<=0.0 or target.health>=hp_before:return
	var count:=0
	if "m1_carbine_b3" in earned or "m3_b2" in earned:
		count=_count_hit(item,actor,target)
		if "m3_b2" in earned and _ordinary(target) and not target.is_dead and count%3==0:
			target.apply_stun(STUN_TIME)
	if not target.is_dead:return
	if "m1_carbine_a2" in earned:actor.grant_avatar_dash()
	if "xm177_a2" in earned:actor.grant_avatar_reload(item)
	var distance:=launch_point.distance_to(target.global_position)
	if "m1_carbine_b3" in earned and count==2:_credit_loaded(item,2)
	if "m3_a3" in earned and distance<=CLOSE_M3:_credit_loaded(item,5)
	if "m21_b2" in earned and distance>=DISTANT_M21 and _special_infected(target):_credit_loaded(item,1)
	if "xm177_b3" in earned and distance<=CLOSE_XM and _special_infected(target):actor.heal(10.0)
	if "ak47_b1" in earned and target.is_elite and randf()<0.30:_credit_loaded(item,item.mag_size)
