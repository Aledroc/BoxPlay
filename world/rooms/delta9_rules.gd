extends RefCounted
## Only the authority holds the draw pile or other players' cards.
const SUITS := ["leaf","lantern","wave","seal"]
var deck := []
var hands := []
var pile := []
var suit := ""
var turn := 0
var direction := 1
var passes := 0
var revision := 0
var ended := false
var message := ""
var played := -1

func _init(count:int) -> void:
	var faces:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/delta9/delta9_deck_manifest.json")).faces
	for id in faces:
		for copy in int(faces[id].deck_copies):deck.append(id)
	deck.shuffle()
	while not str(deck.back()).get_slice("_",1).is_valid_int():deck.shuffle()
	pile.append(deck.pop_back())
	suit = pile.back().get_slice("_",0)
	for i in count:
		hands.append([])
		draw(i,7)

func draw(who:int,count:int) -> int:
	for i in count:
		if deck.is_empty() and pile.size()>1:
			var top = pile.pop_back()
			deck = pile
			pile = [top]
			deck.shuffle()
		if deck.is_empty():return i
		hands[who].append(deck.pop_back())
	return count

static func legal(id:String,color:String,top:String) -> bool:
	return id.begins_with("wild_") or id.begins_with(color+"_") or id.get_slice("_",1)==top.get_slice("_",1)

func next(steps:=1) -> int:
	return posmod(turn+steps*direction,hands.size())

func act(who:int,index:int,color:String,version:int) -> bool:
	if ended or who!=turn or revision!=version:return false
	var hand:Array = hands[turn]
	if index == -1:
		for id in hand:
			if legal(id,suit,pile.back()):return false
		var n := draw(turn,1)
		played = -1
		message = "Добор" if n else "Пас"
		passes = passes+1 if n==0 else 0
		if passes>=hands.size():
			ended = true
			message = "Ничья"
		elif n==0 or not legal(hand.back(),suit,pile.back()):turn = next()
	else:
		if index<0 or index>=hand.size():return false
		var id:String = hand[index]
		if not legal(id,suit,pile.back()) or (id.begins_with("wild_") and not color in SUITS):return false
		played = turn
		passes = 0
		pile.append(hand.pop_at(index))
		suit = color if id.begins_with("wild_") else id.get_slice("_",0)
		message = ""
		var action := id.get_slice("_",1)
		if hand.is_empty():ended = true
		elif action in ["draw2","draw4"]:
			message = "+%d"%draw(next(),2 if action=="draw2" else 4)
			turn = next(2)
		elif action=="reverse":
			direction *= -1
			message = "Смена направления"
			turn = next(2 if hands.size()==2 else 1)
		elif action=="skip":
			message = "Пропуск хода"
			turn = next(2)
		else:turn = next()
	revision += 1
	return true

func bot() -> void:
	var best := "leaf"
	var most := -1
	for key in SUITS:
		var count := 0
		for id in hands[turn]:
			if id.begins_with(key+"_"):count+=1
		if count>most:
			best = key
			most = count
	for i in hands[turn].size():
		if act(turn,i,best,revision):return
	act(turn,-1,"",revision)

func snapshot(seat:int) -> Dictionary:
	var counts := []
	for hand in hands:counts.append(hand.size())
	return {"counts":counts,"own":hands[seat].duplicate(),"stock":deck.size(),"top":pile.back(),
		"turn":turn,"played":played,"suit":suit,"ended":ended,"message":message,"version":revision}
