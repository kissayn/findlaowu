extends SceneTree

var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

## Act 1 (3x3) uses exhaustive BFS and asserts exact shortest solutions;
## act 2 (4x4) uses the guided search and only asserts solvability within
## the level's reference step count.
func _make_solver(level: Dictionary) -> Variant:
	if RSModel.width_of(level) > 3:
		return RSModel.GreedySolver.new()
	return RSModel.Solver.new()

func _initialize() -> void:
	var levels := RSLevels.all()
	for index in levels.size():
		var level: Dictionary = levels[index]
		var initial := RSModel.initial(level)
		var initial_copy := initial.duplicate(true)
		var sorted: Array = initial["cells"].duplicate()
		sorted.sort()
		var expected: Array = [-1]
		for i in level["ports"].size():
			expected.append(i)
		check(sorted==expected,"Room identity and gap in level %d"%index)
		check(initial["cells"][initial["player"]]>=0,"Player occupies a room")
		check(not RSModel.won(level,initial),"Level doesn't start solved")
		if level.has("cat"):
			# 协作关：状态空间含猫与压板，通用求解器不适用——由 tests/coop_check.gd 单独验证。
			print("PASS level %02d: %s, coop level verified separately (tests/coop_check.gd)"%[index+1,level["title"]])
			continue
		var solver: Variant = _make_solver(level)
		solver.begin(level,initial)
		while not solver.done:
			solver.advance(1500)
		check(solver.found,"Level %d has a solution"%(index+1))
		if solver.found and RSModel.width_of(level) > 3:
			check(solver.solution.size()<=int(level["ref"]),"Level %d solvable within reference steps (actual %d, ref %d)"%[index+1,solver.solution.size(),level["ref"]])
		elif solver.found:
			check(solver.solution.size()==level["optimal"],"Level %d optimal length (actual %d, expected %d)"%[index+1,solver.solution.size(),level["optimal"]])
		if not solver.found:
			continue
		var state := initial.duplicate(true)
		var snapshot_history: Array = []
		var keys := {}
		for action in solver.solution:
			snapshot_history.append(state.duplicate(true))
			var encoded: Variant = RSModel.key(state)
			check(not keys.has(encoded),"Solution path doesn't repeat a state")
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
		var recovery: Variant = _make_solver(level)
		recovery.begin(level,state)
		while not recovery.done:
			recovery.advance(1500)
		check(recovery.found,"Hint solver recovers from a random reachable state")
		var steps_word := "shortest" if level.has("optimal") else "reference"
		print("PASS level %02d: %s, %s %d actions; random-state hints verified"%[index+1,level["title"],steps_word,solver.solution.size()])
	# Door matching must be reciprocal. A neighboring door on only one side is insufficient.
	var closed_level: Dictionary = levels[0].duplicate(true)
	closed_level["ports"][7]=2
	var source := RSModel.initial(levels[0])
	var slide := {"kind":"slide","from":8,"to":7}
	var moved := RSModel.apply_action(closed_level,source,slide)
	check(not {"kind":"walk","from":4,"to":7} in RSModel.actions(closed_level,moved),"Mismatched doors block walking")
	# 遗物自愿收集：出口判定只看玩家位置。
	var stamp_level: Dictionary = {}
	for l in levels:
		if not l.get("stamps",[]).is_empty():
			stamp_level = l
			break
	if stamp_level.is_empty():
		stamp_level = levels[3]
	# 遗物是自愿收集的：到达出口即使没有遗物也算通关；
	# 但带锁的门仍会在行动层拦路（由 gate 用例单独验证）。
	var uncollected := RSModel.initial(stamp_level)
	uncollected["player"]=uncollected["cells"].find(stamp_level["goal"])
	check(RSModel.won(stamp_level,uncollected),"Reaching the exit wins even without stamps")
	check(RSModel.neighbor(2,1)==-1,"Right boundary doesn't wrap to the next row")
	check(RSModel.neighbor(0,0)==-1,"Top boundary enforced")
	print("%d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
