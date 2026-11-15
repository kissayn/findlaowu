class_name RSModel
extends RefCounted

## Pure game rules, shared by gameplay and the incremental hint solver.
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BITS := [1, 2, 4, 8]
const OPPOSITE := [4, 8, 1, 2]

static func initial(level: Dictionary) -> Dictionary:
	return {"cells": level["cells"].duplicate(), "player": int(level["player"]), "stamps": 0}

static func neighbor(pos: int, direction: int, width: int = 3) -> int:
	var x: int = pos % width + DIRS[direction].x
	var y: int = pos / width + DIRS[direction].y
	if x < 0 or x >= width or y < 0 or y >= width:
		return -1
	return y * width + x

static func stamp_bit(level: Dictionary, room_id: int) -> int:
	var index: int = level.get("stamps", []).find(room_id)
	return (1 << index) if index >= 0 else 0

static func required(level: Dictionary) -> int:
	return (1 << level.get("stamps", []).size()) - 1

static func won(level: Dictionary, state: Dictionary) -> bool:
	return state["cells"][state["player"]] == level["goal"] and int(state["stamps"]) == required(level)

static func actions(level: Dictionary, state: Dictionary) -> Array:
	var out: Array = []
	var cells: Array = state["cells"]
	var player: int = state["player"]
	var ports: Array = level["ports"]
	for direction in 4:
		var dest := neighbor(player, direction)
		if dest >= 0 and cells[dest] >= 0:
			if int(ports[cells[player]]) & BITS[direction] and int(ports[cells[dest]]) & OPPOSITE[direction]:
				out.append({"kind": "walk", "from": player, "to": dest})
	var gap: int = cells.find(-1)
	for direction in 4:
		var source := neighbor(gap, direction)
		if source >= 0 and source != player:
			out.append({"kind": "slide", "from": source, "to": gap})
	return out

static func apply_action(level: Dictionary, state: Dictionary, action: Dictionary) -> Dictionary:
	var result := state.duplicate(true)
	if action["kind"] == "walk":
		result["player"] = action["to"]
		var room_id: int = result["cells"][action["to"]]
		result["stamps"] = int(result["stamps"]) | stamp_bit(level, room_id)
	else:
		result["cells"][action["to"]] = result["cells"][action["from"]]
		result["cells"][action["from"]] = -1
	return result

static func key(state: Dictionary) -> int:
	var encoded := 0
	for value in state["cells"]:
		encoded = encoded * 9 + int(value) + 1
	return (encoded * 9 + int(state["player"])) * 4 + int(state["stamps"])

## A bounded breadth-first search, advanced in short batches by the main scene.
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
			var state_key := RSModel.key(state)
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
				var next_key := RSModel.key(next)
				if not parents.has(next_key):
					parents[next_key] = [state_key, action]
					queue.append(next)
