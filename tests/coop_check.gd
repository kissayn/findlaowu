extends SceneTree

## 协作关验证：3x3 关用 BFS 求最短步数；4x4 终章回放示范解法确认可解。

func _init() -> void:
	var levels: Array = RSLevels.all()
	var coop: Array = []
	for level in levels:
		if level.has("cat"):
			coop.append(level)
	var failed := 0
	# ---- 3x3 协作关：精确 BFS ----
	for level in coop:
		if RSModel.width_of(level) > 3:
			continue
		var start: Dictionary = RSModel.initial(level)
		var start_key: Variant = RSModel.key(start)
		var parents: Dictionary = {start_key: null}
		var depth: Dictionary = {start_key: 0}
		var queue: Array = [start]
		var head := 0
		var best := -1
		while head < queue.size() and best < 0:
			var s: Dictionary = queue[head]
			head += 1
			var d: int = depth[RSModel.key(s)]
			for action in RSModel.actions(level, s):
				var ns: Dictionary = RSModel.apply_action(level, s, action)
				var k: Variant = RSModel.key(ns)
				if parents.has(k):
					continue
				parents[k] = [RSModel.key(s), action]
				depth[k] = d + 1
				if RSModel.won(level, ns):
					best = d + 1
					break
				queue.append(ns)
		print("%s: optimal=%s (ref=%d)" % [level["title"], str(best), int(level.get("ref",0))])
		if best < 0:
			failed += 1
	# ---- 4x4 终章：示范解法逐步回放 ----
	var finale: Dictionary = coop[coop.size()-1]
	var demo: Array = [
		{"kind":"cat_move","to":14},
		{"kind":"walk","from":13,"to":9},
		{"kind":"walk","from":9,"to":5},
		{"kind":"cat_move","to":8},
		{"kind":"walk","from":5,"to":1},
		{"kind":"walk","from":1,"to":2},
		{"kind":"walk","from":2,"to":3},
	]
	var s: Dictionary = RSModel.initial(finale)
	var ok := true
	for action in demo:
		if not action in RSModel.actions(finale, s):
			print("非法步骤: ", action, "  player=", s["player"], " cat=", s["cat"], " latched=", s["plates_latched"])
			ok = false
			break
		s = RSModel.apply_action(finale, s, action)
	if ok and RSModel.won(finale, s):
		print("你在这头，我在那头: 示范解法成立 7 步 (ref=%d)" % int(finale.get("ref",0)))
	else:
		print("终章示范解法失败")
		failed += 1
	print("coop checks done, failures=", failed)
	quit(1 if failed > 0 else 0)
