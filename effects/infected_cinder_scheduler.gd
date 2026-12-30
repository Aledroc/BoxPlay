extends Node
## Cinders are a decorative effect with a global visual limit. During one
## frame hundreds of rigs can reach the same scorch stage. Select the same
## surviving emitters in request order before allocating any of them.
const CINDERS:=preload("res://effects/infected_cinders.gd")
var _pending:Array[WeakRef]=[]
var _scheduled:=false

static func request(rig:Node)->void:
	if not is_instance_valid(rig) or not rig.is_inside_tree():return
	var visual:=rig.get_parent()
	var actor:=visual.get_parent() if is_instance_valid(visual) else null
	var arena:=actor.get_parent() if is_instance_valid(actor) else null
	if not is_instance_valid(arena) or arena.is_queued_for_deletion():return
	var queue:=arena.get_node_or_null("InfectedCinderScheduler")
	if not is_instance_valid(queue):
		queue=new()
		queue.name="InfectedCinderScheduler"
		arena.add_child(queue)
	queue.enqueue(rig)

func enqueue(rig:Node)->void:
	_pending.append(weakref(rig))
	if not _scheduled:
		_scheduled=true
		flush.call_deferred()

func flush()->void:
	_scheduled=false
	if not is_inside_tree() or is_queued_for_deletion():
		_pending.clear()
		return
	if _pending.is_empty():return
	var pending:=_pending
	_pending=[]
	var active:Array[Node]=[]
	var existing:Dictionary={}
	for emitter in get_tree().get_nodes_in_group(CINDERS.ACTIVE_CINDERS_GROUP):
		if not is_instance_valid(emitter) or emitter.is_queued_for_deletion():continue
		var owner_rig:Node=emitter.get_parent()
		if not is_instance_valid(owner_rig) or owner_rig.is_queued_for_deletion():continue
		active.append(owner_rig)
		existing[owner_rig]=emitter
	var requested:Dictionary={}
	for ref in pending:
		var rig:Node=ref.get_ref()
		if not is_instance_valid(rig) or rig.is_queued_for_deletion() or not rig.is_inside_tree():continue
		requested[rig]=true
		if not active.has(rig):
			active.append(rig)
			# SceneTree group enumeration follows tree order, not event
			# order. Match the old eviction rule, which never evicts
			# the emitter currently requesting admission.
			active.sort_custom(func(a:Node,b:Node)->bool:return b.is_greater_than(a))
			while active.size()>CINDERS.MAX_CINDERS:
				var victim_index:=1 if active[0]==rig else 0
				var victim:Node=active[victim_index]
				active.remove_at(victim_index)
				if existing.has(victim):
					var old:Node=existing[victim]
					old.queue_free()
					existing.erase(victim)
	for rig in active:
		if not requested.has(rig):continue
		var emitter:Node=existing.get(rig)
		if not is_instance_valid(emitter):
			var old:=rig.get_node_or_null("Cinders")
			if is_instance_valid(old):
				old.name="RetiredCinders"+str(old.get_instance_id())
				if not old.is_queued_for_deletion():old.queue_free()
			emitter=CINDERS.new()
			emitter.name="Cinders"
			rig.set("_cinders",emitter)
			rig.add_child(emitter)
		emitter.restart()
