extends RefCounted
## Host-only state for two fictional table challenges.
var mode:String
var alive := []
var held := []
var time := -3.
var turn := 0
var step := 0
var seal := 0
var delay := 0.
var deadline := 0.
var winner := -1
var finished := false
var solo:bool
var last_out := -1
var last_actor := -1
var move_id := 0
var bot_limit := 0.
const POUR_SECONDS := 1.85

func _init(kind:String,count:int) -> void:
	mode = kind
	solo = count==1
	if mode=="foam":time -= POUR_SECONDS*maxi(2,count)
	for i in maxi(count,2):
		alive.append(true)
		held.append(0)
	seal = randi_range(1,9)
	bot_limit = randf_range(18.,34.)

func act(i:int,mask:int,version:int) -> void:
	if finished or not alive[i]:return
	if mode=="foam":
		held[i] = mask & 15
	elif turn==i and time>=delay and step==version:
		last_actor = i
		move_id += 1
		step += 1
		last_out = -1
		if step==seal:
			alive[i] = false
			last_out = i
			step = 0
			seal = randi_range(1,9)
		if alive.count(true)==1:
			finished = true
			winner = alive.find(true)
			return
		turn = (turn+1)%alive.size()
		while not alive[turn]:turn = (turn+1)%alive.size()
		delay = time+1.6
		deadline = time

func advance(dt:float) -> void:
	if finished:return
	time += dt
	if time<0:return
	if mode=="fate":
		if (solo and turn==1 and time>delay+.9) or time>deadline+25.:act(turn,0,step)
		return
	var count := mini(4,1+floori(time/10.))
	var needed := (1<<count)-1
	var grace := time-(count-1)*10.<1.6
	var required := needed>>1 if grace else needed
	if required>0:
		for i in alive.size():
			if not alive[i]:continue
			if solo and i==1:
				if time>bot_limit:alive[i]=false
			elif (held[i]&required)!=required:
				alive[i]=false
	if alive.count(true)<=1 or time>=45.:
		finished = true
		if alive.count(true)==1:winner = alive.find(true)

func snapshot() -> Dictionary:
	return {"actor":last_actor,"move_id":move_id,"time":time,"turn":turn,"step":step,"delay":delay,"out":last_out,
		"alive":alive.duplicate(),"winner":winner,"finished":finished}
