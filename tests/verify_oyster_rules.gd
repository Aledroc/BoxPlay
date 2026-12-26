extends SceneTree
# Standalone authority checks, no scenes, sockets, save data or generated maps.
const Cards = preload("res://world/rooms/delta9_rules.gd")
const Party = preload("res://world/rooms/oyster_party_rules.gd")
const Toast = preload("res://world/rooms/oyster_toast_rules.gd")
func _initialize() -> void:
	seed(139)
	_check_uno()
	_check_toast()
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
		# Initial SPACE, then ten full seconds for the next key.
		for i in players:foam.act(i,1,0)
		foam.advance(3.+players*Party.POUR_SECONDS)
		assert(foam.foam_key_count()==1 and not foam.finished)
		foam.advance(10.1)
		assert(foam.foam_key_count()==2 and not foam.finished)
		foam.advance(8.)
		assert(not foam.finished)
		foam.act(0,3,0)
		foam.advance(2.)
		assert(foam.finished and foam.winner==0)
		# A release of a latched key loses immediately, even during grace.
		foam=Party.new("foam",players)
		for i in players:foam.act(i,1,0)
		foam.advance(3.+players*Party.POUR_SECONDS+.1)
		foam.act(1,0,0)
		assert(not foam.alive[1])
		# A fourth key is due only at second forty, not the moment it appears.
		foam=Party.new("foam",players)
		for i in players:foam.act(i,15,0)
		foam.advance(3.+players*Party.POUR_SECONDS+30.1)
		assert(foam.foam_key_count()==4 and not foam.finished)
		foam.act(0,7,0)
		assert(not foam.alive[0])
	print("OYSTER_RULES_PASS")
	quit()

# Explicit last-card declaration and challenge fixtures. They use only the
# abstract card state, no scene, audio, socket, save data or game weapons.
func _uno_fixture():
	var rules := Cards.new(2)
	rules.hands=[["leaf_1","leaf_3"],["wave_5","wave_6"]]
	rules.pile=["leaf_7"]
	rules.deck=["seal_2","wave_4","lantern_5"]
	rules.suit="leaf"
	return rules

func _check_uno() -> void:
	var rules = _uno_fixture()
	assert(rules.act(0,0,"",0))
	assert(rules.uno_pending==0 and rules.turn==1 and rules.played==0)
	assert(not rules.act(1,Cards.CALL_UNO,"",1))
	assert(not rules.act(0,Cards.CATCH_UNO,"",1))
	assert(not rules.act(0,Cards.CALL_UNO,"",0))
	assert(rules.uno_pending==0 and rules.revision==1)
	assert(rules.act(0,Cards.CALL_UNO,"",1))
	assert(rules.uno_pending==-1 and rules.turn==1 and rules.revision==2 and rules.played==-1)
	assert(not rules.act(1,Cards.CATCH_UNO,"",2))
	assert(rules.snapshot(1).own==rules.hands[1])
	rules=_uno_fixture()
	assert(rules.act(0,0,"",0))
	assert(rules.act(1,Cards.CATCH_UNO,"",1))
	assert(rules.hands[0].size()==3 and rules.turn==1 and rules.revision==2)
	assert(not rules.act(1,Cards.CATCH_UNO,"",2))
	rules=_uno_fixture()
	assert(rules.act(0,0,"",0))
	assert(not rules.act(1,99,"",1))
	assert(rules.uno_pending==0)
	assert(rules.act(1,-1,"",1))
	assert(rules.uno_pending==-1)
	rules=_uno_fixture()
	rules.bot()
	assert(rules.uno_pending==-1 and rules.revision==1 and rules.played==0)

func _check_toast()->void:
	for count in range(1,5):
		assert(is_equal_approx(Toast.start_time(count),-3.-count*Party.POUR_SECONDS))
	assert(is_equal_approx(Toast.lift(0.),0.))
	assert(is_equal_approx(Toast.lift(1.),1.))
	assert(is_equal_approx(Toast.lift(Toast.FINISH_TIME),0.))
	assert(is_equal_approx(Toast.level(0.),1.))
	assert(is_equal_approx(Toast.level(Toast.FINISH_TIME),0.))
