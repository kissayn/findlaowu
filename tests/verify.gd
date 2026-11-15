extends SceneTree

var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func _initialize() -> void:
	var levels := RSLevels.all()
	for index in levels.size():
		var level: Dictionary = levels[index]
		var initial := RSModel.initial(level)
		var initial_copy := initial.duplicate(true)
		var sorted: Array = initial["cells"].duplicate()
		sorted.sort()
		check(sorted==[-1,0,1,2,3,4,5,6,7],"Room identity and gap in level %d"%index)
		check(initial["cells"][initial["player"]]>=0,"Player occupies a room")
		check(not RSModel.won(level,initial),"Level doesn't start solved")
		var solver := RSModel.Solver.new()
		solver.begin(level,initial)
		while not solver.done:
			solver.advance(1500)
		check(solver.found,"Level %d has a solution"%(index+1))
		check(solver.solution.size()==level["optimal"],"Level %d optimal length (actual %d, expected %d)"%[index+1,solver.solution.size(),level["optimal"]])
		var state := initial.duplicate(true)
		var snapshot_history: Array = []
		var keys := {}
		for action in solver.solution:
			snapshot_history.append(state.duplicate(true))
			var encoded := RSModel.key(state)
			check(not keys.has(encoded),"Shortest path doesn't repeat a state")
			keys[encoded]=true
			check(action in RSModel.actions(level,state),"Solution action is legal")
			if action["kind"]=="slide":
				check(action["from"]!=state["player"],"Occupied room can never move")
				check(state["cells"][action["to"]]==-1,"Rooms only slide into gap")
			var previous_mask: int = state["stamps"]
			state=RSModel.apply_action(level,state,action)
			check((int(state["stamps"]) & previous_mask)==previous_mask,"Collected stamps persist")
		check(RSModel.won(level,state),"Solution reaches exit with all stamps")
		check(initial==initial_copy,"Search and transitions leave input state intact")
		while not snapshot_history.is_empty():
			state=snapshot_history.pop_back()
		check(state==initial,"Undo restores whole board, player and stamps")
		# Exercise alternate player paths, not just the solved sequence.
		seed(421+index)
		for _turn in 25:
			var possible := RSModel.actions(level,state)
			if possible.is_empty():
				break
			var action: Dictionary = possible[randi()%possible.size()]
			state=RSModel.apply_action(level,state,action)
			check(state["cells"][state["player"]]>=0,"Random action keeps player on a room")
			check(state["cells"].count(-1)==1,"Random action preserves one gap")
		var recovery := RSModel.Solver.new()
		recovery.begin(level,state)
		while not recovery.done:
			recovery.advance(1500)
		check(recovery.found,"Hint solver recovers from a random reachable state")
		print("PASS level %02d: %s, shortest %d actions; random-state hints verified"%[index+1,level["title"],solver.solution.size()])
	# Door matching must be reciprocal. A neighboring door on only one side is insufficient.
	var closed_level: Dictionary = levels[0].duplicate(true)
	closed_level["ports"][7]=2
	var source := RSModel.initial(levels[0])
	var slide := {"kind":"slide","from":8,"to":7}
	var moved := RSModel.apply_action(closed_level,source,slide)
	check(not {"kind":"walk","from":4,"to":7} in RSModel.actions(closed_level,moved),"Mismatched doors block walking")
	# Reaching the exit before stamps must not finish a level.
	var stamp_level: Dictionary = levels[3]
	var uncollected := RSModel.initial(stamp_level)
	uncollected["player"]=uncollected["cells"].find(stamp_level["goal"])
	check(not RSModel.won(stamp_level,uncollected),"Exit requires every stamp")
	check(RSModel.neighbor(2,1)==-1,"Right boundary doesn't wrap to the next row")
	check(RSModel.neighbor(0,0)==-1,"Top boundary enforced")
	print("%d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
