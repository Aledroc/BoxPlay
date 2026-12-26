extends SceneTree
# Standalone authority checks, no scenes, sockets, save data or generated maps.
const Cards = preload("res://world/rooms/delta9_rules.gd")
const Party = preload("res://world/rooms/oyster_party_rules.gd")
func _initialize() -> void:
	seed(139)
	for players in range(2,5):
		var rules := Cards.new(players)
		assert(rules.deck.size()==107-7*players)
		assert(not rules.act(1,0,"leaf",0))
		assert(not rules.act(0,0,"leaf",-1))
		for step in 1000:
			if rules.ended:break
			rules.bot()
			var count := rules.deck.size()+rules.pile.size()
			for i in players:
				count += rules.hands[i].size()
				assert(rules.snapshot(i).own==rules.hands[i])
			assert(count==108 and rules.revision==step+1)
		assert(rules.ended)
		var fate := Party.new("fate",players)
		for j in 28:
			fate.advance(4.)
			fate.act(fate.turn,0,fate.step)
			if fate.finished:break
		assert(fate.finished and fate.alive.count(true)==1)
		var foam := Party.new("foam",players)
		for i in players:foam.act(i,1,0)
		foam.advance(12.+players*Party.POUR_SECONDS)
		assert(not foam.finished)
		foam.act(0,3,0)
		foam.advance(3.)
		assert(foam.finished and foam.winner==0)
	print("OYSTER_RULES_PASS")
	quit()
