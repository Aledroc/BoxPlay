extends RefCounted
## Host-only state for two fictional table challenges.
var mode:String
var alive := []
var held := []
var missed := []
const FOAM_KEY_COUNT := 3
const SIP_SECONDS := 3.0
const FINAL_GRACE := 5.0
const MUG_SECONDS := SIP_SECONDS*4.0+FINAL_GRACE
const MUG_LIMIT := 6
var foam_revision := 0
var foam_mugs := 0
var foam_sip := 0
var foam_keys:Array[int]=[]
var foam_clock := 0.
var foam_refill := false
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
		missed.append(false)
	seal = randi_range(1,9)
	bot_limit = randf_range(18.,34.)
	if mode=="foam":_new_foam_keys()

func act(i:int,mask:int,version:int) -> void:
	if finished or not alive[i]:return
	if mode=="foam":
		if version!=foam_revision or foam_refill or time<0.:return
		held[i] = mask & 7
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
	var remaining:=minf(dt,time)
	while remaining>0. and not finished:
		var duration:=POUR_SECONDS if foam_refill else SIP_SECONDS+(FINAL_GRACE if foam_sip==3 else 0.)
		var part:=minf(remaining,duration-foam_clock)
		foam_clock+=part
		remaining-=part
		if foam_clock+0.00001<duration:break
		foam_clock=0.
		if foam_refill:
			foam_refill=false
			foam_sip=0
			_new_foam_keys()
			continue
		for i in alive.size():
			if not alive[i]:continue
			if solo and i==1:
				if foam_sip==3 and time>bot_limit:alive[i]=false
			else:
				if held[i]!=7:missed[i]=true
				if foam_sip==3:
					if missed[i]:alive[i]=false
					missed[i]=false
		if foam_sip==3:foam_mugs+=1
		if alive.count(true)<=1 or foam_mugs>=MUG_LIMIT:
			finished=true
			winner=alive.find(true) if alive.count(true)==1 else -1
			break
		if foam_sip==3:
			foam_refill=true
			foam_revision+=1
			for i in held.size():held[i]=0
		else:
			foam_sip+=1
			_new_foam_keys()

func _new_foam_keys()->void:
	var pool:Array[int]=[]
	for k in range(KEY_A,KEY_Z+1):pool.append(k)
	for k in range(KEY_0,KEY_9+1):pool.append(k)
	# No identical key between adjacent prompts; every physical letter/digit is eligible.
	for k in foam_keys:pool.erase(k)
	pool.shuffle()
	foam_keys.assign(pool.slice(0,FOAM_KEY_COUNT))
	foam_revision+=1
	for i in held.size():held[i]=0

func foam_key_count() -> int:
	return FOAM_KEY_COUNT


func snapshot() -> Dictionary:
	return {"actor":last_actor,"move_id":move_id,"time":time,"turn":turn,"step":step,"delay":delay,"out":last_out,
		"alive":alive.duplicate(),"winner":winner,"finished":finished,
		"keys":foam_key_count() if mode=="foam" else 0,
		"foam_keys":foam_keys.duplicate(),"foam_revision":foam_revision,"foam_sip":foam_sip,
		"foam_mugs":foam_mugs,"foam_clock":foam_clock,"foam_refill":foam_refill}
