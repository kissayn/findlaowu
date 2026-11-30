extends SceneTree

## Unit checks for the second-act mechanics: variable grid width, one-way
## valves, item gates, string state keys and the greedy solver.

var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func _initialize() -> void:
	test_neighbor_width()
	test_valve_in()
	test_valve_out()
	test_gate()
	test_stamp_items_fallback()
	test_greedy_four_by_four()
	print("Mechanics: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func test_neighbor_width() -> void:
	check(RSModel.neighbor(3,0,4)==-1,"4x4: up from top row is out of bounds")
	check(RSModel.neighbor(3,1,4)==-1,"4x4: right from the last column is out of bounds")
	check(RSModel.neighbor(2,1,4)==3,"4x4: right within a row stays in the row")
	check(RSModel.neighbor(7,2,4)==11,"4x4: down from row 1 lands on row 2")
	check(RSModel.neighbor(15,3,4)==14,"4x4: left from corner cell 15")

func test_valve_in() -> void:
	# Room 1's left port is "in only": entering is fine, leaving is blocked.
	var level := {
		"ports":[2|4, 8|2, 8, 1|2, 8|1|2, 8|1, 1|2, 8|1],
		"cells":[0,1,2,3,4,5,6,7,-1], "player":0, "goal":7,
		"valves":[{"room":1,"dir":3,"mode":"in"}],
	}
	var state := RSModel.initial(level)
	var walks := _walk_dests(level,state)
	check(walks.has(1),"Valve in: entry into the room is allowed")
	state = RSModel.apply_action(level,state,{"kind":"walk","from":0,"to":1})
	walks = _walk_dests(level,state)
	check(not walks.has(0),"Valve in: leaving through the same port is blocked")
	check(walks.has(2),"Valve in: other ports still work")

func test_valve_out() -> void:
	# Room 1's left port is "out only": entering is blocked, leaving is fine.
	var level := {
		"ports":[2|4, 8|2|4, 8, 1|2, 8|1|2, 8|1, 1|2, 8|1],
		"cells":[0,1,2,3,4,5,6,7,-1], "player":0, "goal":7,
		"valves":[{"room":1,"dir":3,"mode":"out"}],
	}
	var state := RSModel.initial(level)
	check(not _walk_dests(level,state).has(1),"Valve out: entry through the port is blocked")
	state = RSModel.apply_action(level,state,{"kind":"walk","from":0,"to":4})
	state = RSModel.apply_action(level,state,{"kind":"walk","from":4,"to":1})
	# Reach room 1 from above through its top port, then leave through the
	# out-only left port.
	check(_walk_dests(level,state).has(0),"Valve out: leaving through the port is allowed")

func test_gate() -> void:
	# Room 1's left port needs "bell", carried by room 5.
	var level := {
		"ports":[2|4, 8|2, 8, 1|2, 8|1|2, 8|1, 1|2, 8|1],
		"cells":[0,1,2,3,4,5,6,7,-1], "player":0, "goal":7,
		"stamps":[5], "stamp_items":["bell"],
		"gates":[{"room":1,"dir":3,"need":"bell"}],
	}
	var state := RSModel.initial(level)
	check(not _walk_dests(level,state).has(1),"Gate: locked passage blocks the walk")
	state = RSModel.apply_action(level,state,{"kind":"walk","from":0,"to":3})
	state = RSModel.apply_action(level,state,{"kind":"walk","from":3,"to":4})
	state = RSModel.apply_action(level,state,{"kind":"walk","from":4,"to":5})
	check(int(state["stamps"])==1,"Gate: collecting the item sets its bit")
	state = RSModel.apply_action(level,state,{"kind":"walk","from":5,"to":4})
	state = RSModel.apply_action(level,state,{"kind":"walk","from":4,"to":3})
	state = RSModel.apply_action(level,state,{"kind":"walk","from":3,"to":0})
	check(_walk_dests(level,state).has(1),"Gate: collected item unlocks the passage")

func test_stamp_items_fallback() -> void:
	var level := {"stamps":[5],"stamp_item":"fur"}
	check(RSModel.stamp_items(level)==["fur"],"Legacy single stamp_item maps to every collectible")
	check(RSModel.item_bit(level,"fur")==1,"item_bit finds the legacy item")
	check(RSModel.item_bit(level,"bell")==0,"item_bit returns 0 for unknown items")

func test_greedy_four_by_four() -> void:
	var level := {
		"width":4,
		"ports":[15,15,15,15,15,15,15,15,15,15,15,15,15,15,15],
		"cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,-1],
		"player":0,"goal":14,
	}
	var state := RSModel.initial(level)
	check(state["cells"].size()==16,"4x4 level keeps 16 cells")
	# Two different states must never share a key.
	var other := state.duplicate(true)
	other["stamps"] = 1
	check(RSModel.key(state)!=RSModel.key(other),"4x4 string keys separate stamp states")
	var shifted := state.duplicate(true)
	shifted["cells"][0] = -1
	shifted["cells"][15] = 0
	check(RSModel.key(state)!=RSModel.key(shifted),"4x4 string keys separate board states")
	# The greedy solver must find a legal solution on a 4x4 board.
	var solver := RSModel.GreedySolver.new()
	solver.begin(level,state)
	while not solver.done:
		solver.advance(2000)
	check(solver.found,"GreedySolver finds a solution on a 4x4 board")
	check(not solver.exhausted or solver.found,"GreedySolver reports exhaustion honestly")
	if solver.found:
		check(solver.solution.size()<=12,"4x4 trivial board solves within 12 actions (got %d)"%solver.solution.size())
		var replay := state.duplicate(true)
		var keys := {}
		for action in solver.solution:
			check(action in RSModel.actions(level,replay),"Greedy solution action is legal")
			check(not keys.has(RSModel.key(replay)),"Greedy solution never repeats a state")
			keys[RSModel.key(replay)]=true
			replay = RSModel.apply_action(level,replay,action)
		check(RSModel.won(level,replay),"Greedy solution reaches the goal")
	# A gated 4x4: the greedy solver must route through the collectible first.
	# Room 14 has ONLY a left port, so the gated port is its only entrance.
	# The collectible (room 3) sits in a dead-end corner, off every shortest
	# route, so a gated solution must detour past 5 actions.
	var gated := {
		"width":4,
		"ports":[15,15,15,15,15,15,15,15,15,15,15,15,15,15,8],
		"cells":[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,-1],
		"player":0,"goal":14,
		"stamps":[3],"stamp_items":["bell"],
		"gates":[{"room":14,"dir":3,"need":"bell"}],
	}
	var gated_solver := RSModel.GreedySolver.new()
	gated_solver.begin(gated,state)
	while not gated_solver.done:
		gated_solver.advance(2000)
	check(gated_solver.found,"GreedySolver solves a gated 4x4 board")
	if gated_solver.found:
		check(gated_solver.solution.size()>5,"Gated route detours through the dead-end collectible (got %d)"%gated_solver.solution.size())

func _walk_dests(level: Dictionary, state: Dictionary) -> Array:
	var dests: Array = []
	for action in RSModel.actions(level,state):
		if action["kind"]=="walk":
			dests.append(action["to"])
	return dests
