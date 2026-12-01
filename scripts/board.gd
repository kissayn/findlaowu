class_name RSBoard
extends Control

signal room_pressed(room_id: int, slide_only: bool)
signal room_dragged(room_id: int)
const STEP := 196.0
const TILE_SIZE := 184.0
const ORIGIN := Vector2(28, 28)
var grid_width := 3
var step := STEP
var tile_size := TILE_SIZE
var tiles: Dictionary = {}
var level: Dictionary
var state: Dictionary
var font: Font
var hinted_room := -1
var hinted_kind := ""
var cat_mode := false      # 指挥模式：点击可达房间让老吴跑过去
var cat_reach := {}        # 老吴当前可达的房间集合 {room_id: 来源}
var motion := true
var tweens: Array[Tween] = []
var avatar: Avatar
var gap := 0
var drop_zone: GapDrop
static var _box_cache: Dictionary = {}

static func _cached_box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d" % [color.to_html(true), radius, border.to_html(true), width]
	if not _box_cache.has(key):
		_box_cache[key] = RSPalette.box(color, radius, border, width)
	return _box_cache[key]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_zone = GapDrop.new()
	drop_zone.board = self
	drop_zone.size = Vector2(TILE_SIZE,TILE_SIZE)
	add_child(drop_zone)
	avatar = Avatar.new()
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.z_index = 5
	add_child(avatar)

func cell_pos(index: int) -> Vector2:
	return ORIGIN + Vector2(index % grid_width, index / grid_width) * step

func cell_rect(index: int) -> Rect2:
	return Rect2(cell_pos(index), Vector2(TILE_SIZE, TILE_SIZE))

func configure(p_level: Dictionary, p_state: Dictionary, animate: bool = false, reset_avatar: bool = false) -> void:
	level = p_level
	state = p_state
	grid_width = RSModel.width_of(level)
	step = STEP if grid_width <= 3 else 142.0
	tile_size = TILE_SIZE if grid_width <= 3 else 130.0
	for tween in tweens:
		if tween.is_valid():
			tween.kill()
	tweens.clear()
	# 切关时清掉上一关多余的房间贴图（尤其 4x4 → 3x3），否则旧房间会
	# 带着旧的出口/遗物/机关标记、旧尺寸和旧位置叠在新棋盘上。
	for stale_id in tiles.keys():
		if int(stale_id) >= level["ports"].size():
			var stale_tile: RSRoomTile = tiles[stale_id]
			tiles.erase(stale_id)
			stale_tile.queue_free()
	var cells: Array = state["cells"]
	gap = cells.find(-1)
	drop_zone.size = Vector2(tile_size, tile_size)
	drop_zone.position = cell_pos(gap)
	# 昏暗视野：第二幕里只有旅人步行两格范围内的房间是亮着的。
	var visible_cells := {}
	if level.get("dim", false):
		visible_cells[state["player"]] = 0
		var seen := [state["player"]]
		var head := 0
		while head < seen.size():
			var pos: int = seen[head]
			head += 1
			if int(visible_cells[pos]) >= 2:
				continue
			for d in 4:
				var dest := RSModel.neighbor(pos, d, grid_width)
				if dest >= 0 and cells[dest] >= 0 and not visible_cells.has(dest):
					visible_cells[dest] = int(visible_cells[pos]) + 1
					seen.append(dest)
	for room_id in level["ports"].size():
		var tile: RSRoomTile
		if not tiles.has(room_id):
			tile = RSRoomTile.new()
			tile.room_id = room_id
			tile.font = font
			tile.activated.connect(func(id: int, slide_only: bool): room_pressed.emit(id,slide_only))
			add_child(tile)
			tiles[room_id] = tile
		else:
			tile = tiles[room_id]
		tile.size = Vector2(tile_size, tile_size)
		var index: int = cells.find(room_id)
		var target := cell_pos(index)
		if animate and motion:
			var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(tile, "position", target, 0.23)
			tweens.append(tween)
		else:
			tile.position = target
		tile.ports = level["ports"][room_id]
		tile.is_goal = room_id == level["goal"]
		tile.stamp_index = level.get("stamps", []).find(room_id)
		var items: Array = RSModel.stamp_items(level)
		tile.stamp_item = items[tile.stamp_index] if tile.stamp_index >= 0 and tile.stamp_index < items.size() else ""
		tile.collected = (int(state["stamps"]) & RSModel.stamp_bit(level, room_id)) != 0
		tile.occupied = index == state["player"]
		tile.port_valves = {}
		for v in level.get("valves", []):
			if int(v["room"]) == room_id:
				tile.port_valves[int(v["dir"])] = String(v.get("mode","in"))
		tile.port_gates = {}
		for g in level.get("gates", []):
			if int(g["room"]) == room_id:
				if g.has("plate"):
					tile.port_gates[int(g["dir"])] = {"need":"","open":RSModel.plate_gate_open(level,int(g["plate"]),state)}
				else:
					var need: String = String(g["need"])
					tile.port_gates[int(g["dir"])] = {"need":need,"open":RSModel.gate_open(level,need,int(state["stamps"]))}
		# 人猫协作：压板 / 矮洞 / 老吴的位置。
		tile.plate_index = -1
		tile.plate_mode = ""
		tile.plate_on = false
		tile.plate_latched = false
		tile.tunnel_dirs = []
		tile.cat_here = false
		tile.cat_marked = false
		tile.cat_selectable = false
		for i in level.get("plates", []).size():
			var plate: Dictionary = level["plates"][i]
			if int(plate["room"]) == room_id:
				tile.plate_index = i
				tile.plate_mode = String(plate.get("mode","latch"))
				tile.plate_on = int(state.get("cat",-1)) == room_id
				tile.plate_latched = (int(state.get("plates_latched",0)) & (1 << i)) != 0
		for t in level.get("tunnels", []):
			var other: int = int(t["b"]) if int(t["a"]) == room_id else (int(t["a"]) if int(t["b"]) == room_id else -1)
			if other < 0:
				continue
			var my_pos: int = cells.find(room_id)
			var other_pos: int = cells.find(other)
			if my_pos < 0 or other_pos < 0:
				continue
			for d in 4:
				if RSModel.neighbor(my_pos, d, grid_width) == other_pos and not tile.tunnel_dirs.has(d):
					tile.tunnel_dirs.append(d)
		if level.has("cat"):
			tile.cat_here = int(state["cat"]) == room_id
			tile.cat_selectable = tile.cat_here
			tile.cat_marked = cat_mode and cat_reach.has(room_id) and not tile.cat_here
		tile.dimmed = level.get("dim", false) and not visible_cells.has(index)
		tile.hinted = hinted_room == room_id
		tile.action_kind = ""
		tile.can_walk = false
		tile.can_slide = false
		for action in RSModel.actions(level, state):
			if action["kind"] == "cat_move":
				continue
			var source: int = action["to"] if action["kind"] == "walk" else action["from"]
			if source == index:
				if action["kind"] == "walk":
					tile.can_walk = true
				else:
					tile.can_slide = true
					tile.arrow = (cell_pos(action["to"])-cell_pos(action["from"])).normalized()
		tile.action_kind = "walk" if tile.can_walk else "slide" if tile.can_slide else ""
		if tile.hinted:
			tile.action_kind = hinted_kind
		var directions := []
		for d in 4:
			if tile.ports & RSModel.BITS[d]:
				directions.append(["上","右","下","左"][d])
		var instruction := "你站在这里，这个房间暂时不能搬动。" if tile.occupied else ""
		if tile.can_walk and tile.can_slide:
			instruction = "点击房间行走；点击箭头或拖向空位搬房。"
		elif tile.can_walk:
			instruction = "点击走进这个房间。"
		elif tile.can_slide:
			instruction = "点击搬到空位，也可以直接拖动。"
		var extras := PackedStringArray()
		for d in tile.port_valves:
			extras.append("%s口只%s" % [["上","右","下","左"][d], "进" if tile.port_valves[d]=="in" else "出"])
		for d in tile.port_gates:
			var ginfo: Dictionary = tile.port_gates[d]
			if ginfo["open"]:
				extras.append("%s口已开" % [["上","右","下","左"][d]])
			else:
				extras.append("%s口被堵着（需要%s）" % [["上","右","下","左"][d], RSRoomTile.ITEM_NAMES.get(ginfo["need"],"老吴的遗物")])
		var extra_text := "" if extras.is_empty() else "\n" + "；".join(extras)
		tile.tooltip_text = "%s · 门口朝%s\n%s%s" % [RSRoomTile.NAMES[room_id], "、".join(directions),instruction,extra_text]
		tile.update_actions()
	var player_target := cell_pos(state["player"])+Vector2.ONE*tile_size*0.5
	if reset_avatar or not motion:
		avatar.place_at(player_target)
	elif animate:
		avatar.walk_to(player_target)
	elif not avatar.target_position.is_equal_approx(player_target):
		avatar.place_at(player_target)
	queue_redraw()

func _draw() -> void:
	draw_style_box(_cached_box(Color(0.18,0.25,0.32,0.12), 23), Rect2(Vector2(0,10),size))
	draw_style_box(_cached_box(Color("d8e8f1"), 23, Color("b6cddc")), Rect2(Vector2.ZERO,size))
	if not state.is_empty():
		var gap_pos := cell_pos(gap)
		draw_style_box(_cached_box(Color("d2e4ee"), 13,Color("adc9d9")),Rect2(gap_pos,Vector2(tile_size,tile_size)))
		for i in 7:
			var y := gap_pos.y+tile_size*0.11+i*(tile_size-36)/6
			draw_line(Vector2(gap_pos.x+18,y),Vector2(gap_pos.x+tile_size-18,y),Color("c0d6e3"),1,true)
		var center := gap_pos+Vector2.ONE*tile_size*0.5
		draw_line(center+Vector2(-10,0),center+Vector2(10,0),Color("7fa0b5"),1.5,true)
		draw_line(center+Vector2(0,-10),center+Vector2(0,10),Color("7fa0b5"),1.5,true)
		if font:
			draw_string(font,center+Vector2(-35,tile_size*0.24),"空位",HORIZONTAL_ALIGNMENT_CENTER,70,14,Color("5b7d93"))

class Avatar extends Control:
	signal settled()
	const STEP_DURATION := 0.46
	var walking := false
	var phase := 0.0
	var facing := Vector2.DOWN
	var target_position := Vector2.ZERO
	var _waypoints: Array[Vector2] = []
	var _travel: Tween
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO

	func place_at(destination: Vector2) -> void:
		var was_walking := walking
		if _travel and _travel.is_valid():
			_travel.kill()
		_waypoints.clear()
		position = destination
		target_position = destination
		walking = false
		phase = 0.0
		queue_redraw()
		if was_walking:
			settled.emit()

	func walk_to(destination: Vector2) -> void:
		if target_position.is_equal_approx(destination):
			return
		target_position = destination
		_waypoints.append(destination)
		if not walking:
			_next_step()

	func _next_step() -> void:
		if _waypoints.is_empty():
			walking = false
			phase = 0.0
			queue_redraw()
			settled.emit()
			return
		_from = position
		_to = _waypoints.pop_front()
		facing = (_to-_from).normalized()
		walking = true
		_travel = create_tween()
		_travel.tween_method(_walk_frame,0.0,1.0,STEP_DURATION)
		_travel.tween_callback(_next_step)

	func _walk_frame(progress: float) -> void:
		position = _from.lerp(_to,smoothstep(0,1,progress))
		phase = progress*TAU*2.0
		queue_redraw()

	func _draw() -> void:
		var stride := sin(phase) if walking else 0.0
		var bob := -absf(stride)*2.0
		var mirror := -1.0 if facing.x < -0.5 else 1.0
		var skin := Color("f4d8ad")
		var trousers := Color("46513f")
		var shoes := Color("2b392e")
		draw_set_transform(Vector2(0,28),0,Vector2(1.45-absf(stride)*0.08,0.34))
		draw_circle(Vector2.ZERO,12,Color(0.18,0.25,0.17,0.18))
		draw_set_transform(Vector2(0,bob),stride*0.018,Vector2(mirror,1))
		# Alternating knees and boots make each footfall visible in all four directions.
		for side in [-1.0,1.0]:
			var swing: float = stride*side
			var hip := Vector2(side*5,12)
			var knee := Vector2(side*6+swing*2,20-swing*1.5)
			var foot := Vector2(side*6+swing*3,27-swing*3)
			draw_line(hip,knee,trousers,5,true)
			draw_line(knee,foot,trousers,4.5,true)
			draw_line(foot+Vector2(-2,0),foot+Vector2(4,0),shoes,4.5,true)
		# The far arm swings behind the coat, opposite to the near leg.
		var far_hand := Vector2(13-stride*4,10+stride*3)
		draw_line(Vector2(8,-1),far_hand,Color("a65136"),5,true)
		draw_circle(far_hand,2.8,skin)
		draw_style_box(RSPalette.box(Color("b65e40"),8,Color("914c34")),Rect2(-11,-6,22,24))
		draw_line(Vector2(-5,-2),Vector2(-5,13),Color("e5b576"),3,true)
		draw_circle(Vector2(0,-12),10,skin)
		if facing.y < -0.5:
			draw_circle(Vector2(0,-15),9,Color("4a5141"))
			draw_style_box(RSPalette.box(Color("d09b60"),4,Color("996b43")),Rect2(-7,-2,14,15))
		else:
			draw_arc(Vector2(0,-14),9,PI,TAU,24,Color("4a5141"),5,true)
			if absf(facing.x)>0.5:
				draw_circle(Vector2(4,-12),1.2,shoes)
			else:
				draw_circle(Vector2(-3,-12),1.1,shoes)
				draw_circle(Vector2(3,-12),1.1,shoes)
		var near_hand := Vector2(-13+stride*4,10-stride*3)
		draw_line(Vector2(-8,-1),near_hand,Color("bf6948"),5,true)
		draw_circle(near_hand,2.8,skin)
		draw_set_transform(Vector2.ZERO)

class GapDrop extends Control:
	var board: RSBoard

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not data is Dictionary or data.get("type","") != "roomshift_room":
			return false
		var source: int = board.state["cells"].find(data.get("room_id",-2))
		for action in RSModel.actions(board.level,board.state):
			if action["kind"]=="slide" and action["from"]==source:
				return true
		return false

	func _drop_data(at_position: Vector2, data: Variant) -> void:
		if _can_drop_data(at_position,data):
			board.room_dragged.emit(data["room_id"])
