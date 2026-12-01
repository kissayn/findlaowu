class_name RSModel
extends RefCounted

## Pure game rules, shared by gameplay and the hint solvers.
## Grid width comes from the level data ("width", default 3) so the same
## rules cover both the 3x3 first act and the 4x4 second act.
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BITS := [1, 2, 4, 8]
## Opposite-direction BIT per direction (legacy port matching).
const OPPOSITE := [4, 8, 1, 2]
## Opposite-direction INDEX (上↔下, 右↔左), for valve/gate lookups.
const OPPOSITE_DIR := [2, 3, 0, 1]

static func initial(level: Dictionary) -> Dictionary:
	var state := {"cells": level["cells"].duplicate(), "player": int(level["player"]), "stamps": 0}
	# 人猫协作关：老吴是独立角色，压板有已触发（卡榫）状态。
	if level.has("cat"):
		state["cat"] = int(level["cat"])
		state["plates_latched"] = 0
	return state

static func width_of(level: Dictionary) -> int:
	return int(level.get("width", 3))

static func neighbor(pos: int, direction: int, width: int = 3) -> int:
	var x: int = pos % width + DIRS[direction].x
	var y: int = pos / width + DIRS[direction].y
	if x < 0 or x >= width or y < 0 or y >= width:
		return -1
	return y * width + x

static func stamp_bit(level: Dictionary, room_id: int) -> int:
	var index: int = level.get("stamps", []).find(room_id)
	return (1 << index) if index >= 0 else 0

## Per-collectible item names: "stamp_items" aligns with "stamps"; a single
## legacy "stamp_item" string applies to every collectible in the level.
static func stamp_items(level: Dictionary) -> Array:
	var stamps: Array = level.get("stamps", [])
	var items: Array = level.get("stamp_items", [])
	if items.size() == stamps.size():
		return items
	var single: String = level.get("stamp_item", "")
	var out: Array = []
	for i in stamps.size():
		out.append(single)
	return out

static func item_bit(level: Dictionary, item: String) -> int:
	var index: int = stamp_items(level).find(item)
	return (1 << index) if index >= 0 else 0

static func required(level: Dictionary) -> int:
	return (1 << level.get("stamps", []).size()) - 1

static func won(level: Dictionary, state: Dictionary) -> bool:
	# 抵达出口即通关。遗物不再强制收集——带锁的门仍会物理拦路，
	# 需要的遗物玩家自然得去取；其余遗物成为自愿收集的纪念品。
	return state["cells"][state["player"]] == level["goal"]

## ---- 机关判定（单向阀 / 道具门） ----
## 阀门：mode "in" = 只进不出（可穿过它进入房间，不可从房间穿过它离开）；
##       mode "out" = 只出不进。门：需要指定道具才可通过，双向都拦。

static func valve_blocks_exit(level: Dictionary, room_id: int, direction: int) -> bool:
	for v in level.get("valves", []):
		if int(v["room"]) == room_id and int(v["dir"]) == direction:
			return String(v.get("mode", "in")) == "in"
	return false

static func valve_blocks_entry(level: Dictionary, room_id: int, direction: int) -> bool:
	for v in level.get("valves", []):
		if int(v["room"]) == room_id and int(v["dir"]) == direction:
			return String(v.get("mode", "in")) == "out"
	return false

static func gate_need(level: Dictionary, room_id: int, direction: int) -> String:
	for g in level.get("gates", []):
		if int(g["room"]) == room_id and int(g["dir"]) == direction:
			return String(g.get("need",""))
	return ""

static func gate_open(level: Dictionary, need: String, stamps: int) -> bool:
	return need == "" or (stamps & item_bit(level, need)) != 0

## 压板门：由老吴踩压板控制。"latch" 踩过即卡榫常开；"hold" 猫站在压板上才开。
static func plate_gate_open(level: Dictionary, plate_index: int, state: Variant) -> bool:
	if state == null:
		return false
	var plates: Array = level.get("plates", [])
	if plate_index < 0 or plate_index >= plates.size():
		return false
	var plate: Dictionary = plates[plate_index]
	if String(plate.get("mode", "latch")) == "hold":
		return int(state.get("cat", -1)) == int(plate["room"])
	return (int(state.get("plates_latched", 0)) & (1 << plate_index)) != 0

static func plate_gate_blocked(level: Dictionary, room_id: int, direction: int, state: Variant) -> bool:
	for i in level.get("gates", []).size():
		var g: Dictionary = level["gates"][i]
		if int(g["room"]) == room_id and int(g["dir"]) == direction and g.has("plate"):
			return not plate_gate_open(level, i, state)
	return false

## 从 from_room 的 direction 侧管口走向 to_room：双向检查阀与门。
## state 传入时还会检查压板门（协作关）。
static func passage_blocked(level: Dictionary, from_room: int, direction: int, to_room: int, stamps: int, state: Variant = null) -> bool:
	if valve_blocks_exit(level, from_room, direction):
		return true
	var back: int = OPPOSITE_DIR[direction]
	if valve_blocks_entry(level, to_room, back):
		return true
	if not gate_open(level, gate_need(level, from_room, direction), stamps):
		return true
	if not gate_open(level, gate_need(level, to_room, back), stamps):
		return true
	if plate_gate_blocked(level, from_room, direction, state):
		return true
	if plate_gate_blocked(level, to_room, back, state):
		return true
	return false

static func actions(level: Dictionary, state: Dictionary) -> Array:
	var out: Array = []
	var width := width_of(level)
	var cells: Array = state["cells"]
	var player: int = state["player"]
	var ports: Array = level["ports"]
	for direction in 4:
		var dest := neighbor(player, direction, width)
		if dest >= 0 and cells[dest] >= 0:
			if int(ports[cells[player]]) & BITS[direction] and int(ports[cells[dest]]) & OPPOSITE[direction]:
				if not passage_blocked(level, cells[player], direction, cells[dest], int(state["stamps"]), state):
					out.append({"kind": "walk", "from": player, "to": dest})
	var gap: int = cells.find(-1)
	for direction in 4:
		var source := neighbor(gap, direction, width)
		if source >= 0 and source != player:
			out.append({"kind": "slide", "from": source, "to": gap})
	# 协作关：指挥老吴跑到任意可达房间（一次指令跑完整条路）。
	if level.has("cat"):
		var here: int = int(state["cat"])
		for room_id in cat_reachable(level, state).keys():
			if room_id != here:
				out.append({"kind": "cat_move", "to": room_id})
	return out

static func apply_action(level: Dictionary, state: Dictionary, action: Dictionary) -> Dictionary:
	var result := state.duplicate(true)
	if action["kind"] == "walk":
		result["player"] = action["to"]
		var room_id: int = result["cells"][action["to"]]
		result["stamps"] = int(result["stamps"]) | stamp_bit(level, room_id)
	elif action["kind"] == "cat_move":
		var parents: Dictionary = cat_reachable(level, state)
		var target: int = int(action["to"])
		# 沿途踩到的卡榫压板会被永久触发。
		var room_id: int = target
		while room_id != -1 and room_id != int(state["cat"]):
			for i in level.get("plates", []).size():
				var plate: Dictionary = level["plates"][i]
				if int(plate["room"]) == room_id and String(plate.get("mode", "latch")) == "latch":
					result["plates_latched"] = int(result.get("plates_latched", 0)) | (1 << i)
			room_id = int(parents.get(room_id, -1))
		result["cat"] = target
	else:
		result["cells"][action["to"]] = result["cells"][action["from"]]
		result["cells"][action["from"]] = -1
	return result

## ---- 人猫协作：矮洞与老吴的跑动 ----
## 矮洞是两间房之间的地面小洞：不需要管口对齐，永远通行，但只有猫能钻。

static func has_tunnel(level: Dictionary, a: int, b: int) -> bool:
	for t in level.get("tunnels", []):
		if (int(t["a"]) == a and int(t["b"]) == b) or (int(t["a"]) == b and int(t["b"]) == a):
			return true
	return false

## 老吴的可达图：管口对齐的门（闸门需为开）或矮洞。返回 {房间id: 来源房间id}。
static func cat_reachable(level: Dictionary, state: Dictionary) -> Dictionary:
	var width := width_of(level)
	var cells: Array = state["cells"]
	var start: int = int(state["cat"])
	var parents: Dictionary = {start: -1}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var room_id: int = queue[head]
		head += 1
		var pos: int = cells.find(room_id)
		if pos < 0:
			continue
		for d in 4:
			var dest := neighbor(pos, d, width)
			if dest < 0 or cells[dest] < 0:
				continue
			var other: int = cells[dest]
			if parents.has(other):
				continue
			if has_tunnel(level, room_id, other):
				parents[other] = room_id
				queue.append(other)
			elif int(level["ports"][room_id]) & BITS[d] and int(level["ports"][other]) & OPPOSITE[d]:
				if not passage_blocked(level, room_id, d, other, int(state["stamps"]), state):
					parents[other] = room_id
					queue.append(other)
	return parents

## State key. Small boards keep the compact integer encoding; larger boards
## (4x4) would overflow int64 with a positional encoding, so use a string.
static func key(state: Dictionary) -> Variant:
	var cells: Array = state["cells"]
	var n := cells.size()
	# 协作关：猫的位置与压板状态也参与去重（用字符串键，避免编码溢出）。
	if state.has("cat"):
		var cat_parts := PackedStringArray()
		for value in cells:
			cat_parts.append(str(int(value) + 1))
		cat_parts.append(str(int(state["player"])))
		cat_parts.append(str(int(state["cat"])))
		cat_parts.append(str(int(state.get("plates_latched", 0))))
		return "c|" + "|".join(cat_parts)
	if n <= 9:
		var encoded := 0
		for value in cells:
			encoded = encoded * n + int(value) + 1
		return (encoded * n + int(state["player"])) * 4 + int(state["stamps"])
	var parts := PackedStringArray()
	for value in cells:
		parts.append(str(int(value) + 1))
	parts.append(str(int(state["player"])))
	parts.append(str(int(state["stamps"])))
	return "|".join(parts)

## A bounded breadth-first search, advanced in short batches by the main scene.
## Exact (shortest solutions) but only tractable on the 3x3 boards.
class Solver extends RefCounted:
	var level: Dictionary
	var queue: Array = []
	var parents: Dictionary = {}
	var cursor := 0
	var done := false
	var found := false
	var exhausted := false
	var solution: Array = []
	var limit := 220000

	func begin(p_level: Dictionary, state: Dictionary) -> void:
		level = p_level
		queue = [state.duplicate(true)]
		parents = {RSModel.key(state): null}
		cursor = 0
		done = false
		found = false
		exhausted = false
		solution = []

	func advance(batch: int = 350) -> void:
		for _i in batch:
			if done:
				return
			if cursor >= queue.size() or parents.size() >= limit:
				done = true
				exhausted = parents.size() >= limit
				return
			var state: Dictionary = queue[cursor]
			cursor += 1
			var state_key: Variant = RSModel.key(state)
			if RSModel.won(level, state):
				found = true
				done = true
				while parents[state_key] != null:
					var entry: Array = parents[state_key]
					solution.push_front(entry[1])
					state_key = entry[0]
				queue.clear()
				return
			for action in RSModel.actions(level, state):
				var next := RSModel.apply_action(level, state, action)
				var next_key: Variant = RSModel.key(next)
				if not parents.has(next_key):
					parents[next_key] = [state_key, action]
					queue.append(next)

## Best-first search for the 4x4 boards. The sliding-state space there is far
## too large for exhaustive BFS, so hints and reference solutions use this
## guided search instead. Not guaranteed optimal; solutions are labelled
## "参考步数" in the UI rather than "最短解法".
class GreedySolver extends RefCounted:
	var level: Dictionary
	var heap: MinHeap
	var parents: Dictionary = {}
	var best_g: Dictionary = {}
	var expanded := 0
	var done := false
	var found := false
	var exhausted := false
	var solution: Array = []
	var limit := 400000

	func begin(p_level: Dictionary, state: Dictionary) -> void:
		level = p_level
		heap = MinHeap.new()
		var start_key: Variant = RSModel.key(state)
		parents = {start_key: null}
		best_g = {start_key: 0}
		heap.push([_heuristic(state), 0, state.duplicate(true), start_key])
		expanded = 0
		done = false
		found = false
		exhausted = false
		solution = []

	func advance(batch: int = 400) -> void:
		for _i in batch:
			if done:
				return
			if heap.is_empty() or expanded >= limit:
				done = true
				exhausted = heap.is_empty()
				return
			var node: Array = heap.pop()
			expanded += 1
			var state: Dictionary = node[2]
			var state_key: Variant = node[3]
			if RSModel.won(level, state):
				found = true
				done = true
				while parents[state_key] != null:
					var entry: Array = parents[state_key]
					solution.push_front(entry[1])
					state_key = entry[0]
				return
			var g: int = int(best_g[state_key])
			for action in RSModel.actions(level, state):
				var next := RSModel.apply_action(level, state, action)
				var next_key: Variant = RSModel.key(next)
				var next_g := g + 1
				if best_g.has(next_key) and int(best_g[next_key]) <= next_g:
					continue
				parents[next_key] = [state_key, action]
				best_g[next_key] = next_g
				# Weighted A*: bias toward the goal so hints resolve fast on
				# sparse 4x4 boards, at the cost of optimality (act 2 only
				# promises a reference solution, never the shortest one).
				heap.push([next_g + 4 * _heuristic(next), expanded * 8 + heap.data.size(), next, next_key])

	## Guided estimate: BFS the current pipe connectivity from the player's
	## cell; aim at the nearest uncollected collectible, else the exit. If the
	## objective is unreachable right now, fall back to grid distance plus a
	## penalty so slides toward connecting the route are preferred.
	func _heuristic(state: Dictionary) -> int:
		var width := RSModel.width_of(level)
		var cells: Array = state["cells"]
		var player: int = int(state["player"])
		var goal: int = int(level["goal"])
		var stamps: int = int(state["stamps"])
		var dist := {player: 0}
		var queue := [player]
		var head := 0
		while head < queue.size():
			var pos: int = queue[head]
			head += 1
			for direction in 4:
				var dest := RSModel.neighbor(pos, direction, width)
				if dest < 0 or cells[dest] < 0 or dist.has(dest):
					continue
				if int(level["ports"][cells[pos]]) & RSModel.BITS[direction] and int(level["ports"][cells[dest]]) & RSModel.OPPOSITE[direction]:
					if RSModel.passage_blocked(level, cells[pos], direction, cells[dest], stamps):
						continue
					dist[dest] = int(dist[pos]) + 1
					queue.append(dest)
		var best := -1
		var best_d := 1 << 30
		var stamp_rooms: Array = level.get("stamps", [])
		# 只有被门需要的遗物才值得绕路；自愿收集的遗物不作为导航目标。
		var needed_items := {}
		for g in level.get("gates", []):
			needed_items[String(g["need"])] = true
		var items := RSModel.stamp_items(level)
		for i in stamp_rooms.size():
			if stamps & (1 << i) or not needed_items.has(String(items[i])):
				continue
			var idx: int = cells.find(stamp_rooms[i])
			if idx >= 0 and dist.has(idx) and int(dist[idx]) < best_d:
				best_d = int(dist[idx])
				best = idx
		# goal 存的是房间 id，必须先换算成它当前所在的格子。
		var goal_cell := cells.find(goal)
		if best < 0 and goal_cell >= 0 and dist.has(goal_cell):
			best = goal_cell
			best_d = int(dist[goal_cell])
		if best >= 0:
			return best_d
		var px := player % width
		var py := player / width
		if goal_cell < 0:
			goal_cell = cells.size() - 1
		var fallback := absi(goal_cell % width - px) + absi(goal_cell / width - py)
		return fallback + 4

	## Minimal binary heap ordered by (priority, tiebreaker).
	class MinHeap extends RefCounted:
		var data: Array = []

		func push(item: Array) -> void:
			data.append(item)
			var i := data.size() - 1
			while i > 0:
				var p := (i - 1) / 2
				if _less(data[i], data[p]):
					var tmp: Array = data[i]
					data[i] = data[p]
					data[p] = tmp
					i = p
				else:
					break

		func pop() -> Array:
			var top: Array = data[0]
			var last: Array = data.pop_back()
			if not data.is_empty():
				data[0] = last
				var i := 0
				while true:
					var l := i * 2 + 1
					var r := l + 1
					var m := i
					if l < data.size() and _less(data[l], data[m]):
						m = l
					if r < data.size() and _less(data[r], data[m]):
						m = r
					if m == i:
						break
					var tmp: Array = data[i]
					data[i] = data[m]
					data[m] = tmp
					i = m
			return top

		func is_empty() -> bool:
			return data.is_empty()

		func _less(a: Array, b: Array) -> bool:
			return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])
