class_name RSBoard
extends Control

signal room_pressed(room_id: int, slide_only: bool)
signal room_dragged(room_id: int)
const STEP := 196.0
const TILE_SIZE := 184.0
const ORIGIN := Vector2(28, 28)
var tiles: Dictionary = {}
var level: Dictionary
var state: Dictionary
var font: Font
var hinted_room := -1
var hinted_kind := ""
var motion := true
var tweens: Array[Tween] = []
var avatar: Avatar
var gap := 0
var drop_zone: GapDrop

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
	return ORIGIN + Vector2(index%3, index/3) * STEP

func configure(p_level: Dictionary, p_state: Dictionary, animate: bool = false, reset_avatar: bool = false) -> void:
	level = p_level
	state = p_state
	for tween in tweens:
		if tween.is_valid():
			tween.kill()
	tweens.clear()
	var cells: Array = state["cells"]
	gap = cells.find(-1)
	drop_zone.position = cell_pos(gap)
	for room_id in 8:
		var tile: RSRoomTile
		if not tiles.has(room_id):
			tile = RSRoomTile.new()
			tile.room_id = room_id
			tile.font = font
			tile.size = Vector2(TILE_SIZE, TILE_SIZE)
			tile.activated.connect(func(id: int, slide_only: bool): room_pressed.emit(id,slide_only))
			add_child(tile)
			tiles[room_id] = tile
		else:
			tile = tiles[room_id]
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
		tile.collected = (int(state["stamps"]) & RSModel.stamp_bit(level, room_id)) != 0
		tile.occupied = index == state["player"]
		tile.hinted = hinted_room == room_id
		tile.action_kind = ""
		tile.can_walk = false
		tile.can_slide = false
		for action in RSModel.actions(level, state):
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
		tile.tooltip_text = "%s · 门口朝%s\n%s" % [RSRoomTile.NAMES[room_id], "、".join(directions),instruction]
		tile.update_actions()
	var player_target := cell_pos(state["player"])+Vector2.ONE*TILE_SIZE*0.5
	if reset_avatar or not motion:
		avatar.place_at(player_target)
	elif animate:
		avatar.walk_to(player_target)
	elif not avatar.target_position.is_equal_approx(player_target):
		avatar.place_at(player_target)
	queue_redraw()

func _draw() -> void:
	draw_style_box(RSPalette.box(Color(0.22,0.26,0.18,0.10), 23), Rect2(Vector2(0,10),size))
	draw_style_box(RSPalette.box(Color("dddccf"), 23, Color("cacbbd")), Rect2(Vector2.ZERO,size))
	if not state.is_empty():
		var gap_pos := cell_pos(gap)
		draw_style_box(RSPalette.box(Color("d4d6c8"), 13,Color("bcc2b0")),Rect2(gap_pos,Vector2(TILE_SIZE,TILE_SIZE)))
		for i in 7:
			var y := gap_pos.y+20+i*24
			draw_line(Vector2(gap_pos.x+18,y),Vector2(gap_pos.x+TILE_SIZE-18,y),Color("c8ccbc"),1,true)
		var center := gap_pos+Vector2.ONE*TILE_SIZE*0.5
		draw_line(center+Vector2(-10,0),center+Vector2(10,0),Color("8e9b83"),1.5,true)
		draw_line(center+Vector2(0,-10),center+Vector2(0,10),Color("8e9b83"),1.5,true)
		if font:
			draw_string(font,center+Vector2(-35,38),"空位",HORIZONTAL_ALIGNMENT_CENTER,70,14,Color("63735c"))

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
