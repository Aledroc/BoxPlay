extends Node
## Only the existing barrel artwork, a display-only host fixture in its
## existing visual group, and client sprite replication. No gameplay action,
## collision, spawning from a weapon, damage, fuse or detonation is tested.
const PORT:=17992
const ART:=preload("res://assets/sprites/objects/barrel.svg")
var role:="host"
var baseline:=false
var nm:Node
var lobby:LobbyWorld
var fixtures:Array[Node2D]=[]
var ack:=-2
var step:=-1
var expected:Dictionary={}
var received_at:=0
var started:=0
var last_ready:=0
var final_at:=0
var samples:=0
var failures:=0
var previous:Dictionary={}

func _ready()->void:
	for a in OS.get_cmdline_user_args():
		if a=="--client":role="client"
		if a=="--baseline":baseline=true
	nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_barrel_art_expected":expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	if role=="host":assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)
	call_deferred("launch_lobby")
	started=Time.get_ticks_msec()

func launch_lobby()->void:
	lobby=load("res://world/lobby_world.tscn").instantiate()
	get_tree().root.add_child(lobby);get_tree().current_scene=lobby

func fixture(pos:Vector2,slot:int)->Node2D:
	var root:=Node2D.new();root.name="DisplayOnlyBarrelFixture%d"%slot;root.position=pos
	root.set_meta("qa_client_origin_slot",slot)
	var visual:=Node2D.new();visual.name="VisualRoot";root.add_child(visual)
	var spr:=Sprite2D.new();spr.name="Sprite2D";spr.texture=ART;spr.position=Vector2(0,-6);spr.scale=Vector2(.1,.1);visual.add_child(spr)
	lobby.entities.add_child(root);root.add_to_group("barrels")
	return root

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started>80000:push_error(role+" lobby barrel visual timeout");get_tree().quit(1);return
	if not is_instance_valid(lobby) or not lobby.is_node_ready() or lobby.players.size()<2:return
	if role=="host":
		var last:=0 if baseline else 4
		if ack==step and step<last:
			step+=1;advance(step)
		elif ack==last:
			if final_at==0:final_at=now
			elif now-final_at>600:
				print("HOST_LOBBY_BARREL_VISUAL_RESULT baseline=",baseline," failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>600:
			last_ready=now;nm.send_client_ping(Vector2(-10000.,-1.))
		if expected.is_empty() or now-received_at<1150:return
		var found:Dictionary={}
		var duplicates:=false
		for node in lobby.entities.get_children():
			if node.has_meta("lobby_barrel_visual_id"):
				var sid:=int(node.get_meta("lobby_barrel_visual_id"))
				if found.has(sid):duplicates=true
				found[sid]=node
		var count:int=found.size()
		var fixed:=0
		for node in lobby._puppet_barrels:
			if is_instance_valid(node):fixed+=1
		var sample:=int(expected.sample)
		var good:=fixed==2 and not duplicates
		if baseline:
			good=good and count==0 and expected.entries.size()==2
			print("CLIENT_LOBBY_BARREL_BASELINE host_visible=",expected.entries.size()," client_visible=",count," range=",fixed," reproduced=",good)
		else:
			good=good and count==expected.entries.size()
			for e in expected.entries:
				var sid:=int(e.id)
				var node:Node2D=found.get(sid) as Node2D
				if not is_instance_valid(node):good=false;continue
				var art:=node.get_node_or_null("Sprite2D") as Sprite2D
				good=good and node.get_script()==null and node.global_position.distance_to(Vector2(e.pos))<.03 and is_instance_valid(art) and art.texture==ART and art.is_visible_in_tree() and art.global_transform.origin.distance_to(Vector2(e.art_pos))<.03 and absf(art.global_rotation-float(e.rot))<.01 and art.global_scale.distance_to(Vector2(e.scale))<.003
				if previous.has(sid):good=good and int(previous[sid])==node.get_instance_id()
				previous[sid]=node.get_instance_id()
			for sid in previous.keys():
				if not found.has(sid):previous.erase(sid)
			print("CLIENT_LOBBY_BARREL_VISUAL sample=",sample," dynamics=",count," fixed=",fixed," duplicates=",duplicates," ok=",good)
		if not good:failures+=1
		samples+=1;expected={}
		nm.send_client_ping(Vector2(-10000.,float(sample)))
		if sample==(0 if baseline else 4):
			print("CLIENT_LOBBY_BARREL_VISUAL_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.6).timeout
			get_tree().quit(1 if failures else 0)

func advance(n:int)->void:
	match n:
		0:
			fixtures=[fixture(Vector2(343,290),1),fixture(Vector2(420,211),2)]
		1:
			fixtures[1].position+=Vector2(12.,17.)
			var art:=fixtures[1].get_node("VisualRoot/Sprite2D") as Sprite2D
			art.rotation=.18;art.scale=Vector2(.11,.11)
		2:fixtures[0].hide()
		3:
			fixtures[0].show()
			fixtures[1].queue_free()
			fixtures.remove_at(1)
			await get_tree().process_frame
		4:
			for f in fixtures:f.queue_free()
			fixtures.clear();await get_tree().process_frame
	var entries:Array=[]
	for f in fixtures:
		if not is_instance_valid(f) or not f.is_visible_in_tree():continue
		var spr:=f.get_node("VisualRoot/Sprite2D") as Sprite2D
		entries.append({"id":f.get_instance_id(),"pos":f.global_position,"art_pos":spr.global_position,"rot":spr.global_rotation,"scale":spr.global_scale})
	lobby._broadcast_lobby_snapshot()
	nm.send_world_event("qa_barrel_art_expected",{"sample":n,"entries":entries})
	print("HOST_LOBBY_BARREL_VISUAL sample=",n," visible=",entries.size())
