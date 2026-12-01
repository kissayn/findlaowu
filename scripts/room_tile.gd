class_name RSRoomTile
extends Button

signal activated(room_id: int, slide_only: bool)

var room_id := 0
var ports := 0
var is_goal := false
var stamp_index := -1
var stamp_item := ""
var collected := false
var occupied := false
var port_valves := {}   # dir -> "in"(只进不出) / "out"(只出不进)
var port_gates := {}    # dir -> {"need":道具,"open":bool}
var dimmed := false     # 昏暗视野：离旅人太远的房间看不清
var action_kind := ""
var can_walk := false
var can_slide := false
var slide_button: Button
var _dragged := false
var arrow := Vector2.ZERO
var hinted := false
var hint_pulse := 0.0
var _pulse := 0.0
# 人猫协作：矮洞 / 压板 / 老吴。
var plate_index := -1
var plate_mode := ""        # latch(踩过卡榫常开) / hold(踩住才开)
var plate_on := false       # 老吴正站在压板上
var plate_latched := false  # 卡榫压板已触发
var tunnel_dirs: Array = [] # 与邻房之间有矮洞的方向
var cat_here := false       # 老吴在这个房间
var cat_marked := false     # 指挥模式下老吴可达的房间
var cat_selectable := false # 点击这只猫进入指挥模式
var ink := RSPalette.INK
var muted := RSPalette.MUTED
var font: Font
const NAMES := ["井口", "干渠", "三岔口", "涵洞", "回水弯", "滤网间", "旧泵房", "深处",
	"泵厅", "集水井", "沉沙池", "配水间", "格栅廊", "泄水槽", "深井", "底站"]
const ITEM_NAMES := {"bell":"铃铛","fur":"猫毛","strip":"猫条","collar":"项圈","paw":"爪印","yarn":"毛线球","fish":"小鱼干"}
static var _box_cache: Dictionary = {}

static func _cached_box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d" % [color.to_html(true), radius, border.to_html(true), width]
	if not _box_cache.has(key):
		_box_cache[key] = RSPalette.box(color, radius, border, width)
	return _box_cache[key]

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	pressed.connect(func():
		if not _dragged:
			activated.emit(room_id, false)
	)
	slide_button = Button.new()
	slide_button.size = Vector2(44,44)
	slide_button.position = size*0.5+Vector2(28,0)-Vector2(22,22)
	slide_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slide_button.tooltip_text = "把这个房间搬进空位，也可以直接拖动房间。"
	slide_button.add_theme_font_override("font",font)
	slide_button.add_theme_font_size_override("font_size",25)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		slide_button.add_theme_color_override(key,RSPalette.GREEN)
	slide_button.add_theme_stylebox_override("normal",_cached_box(Color("f5fbfe"),22,RSPalette.GREEN,2))
	slide_button.add_theme_stylebox_override("hover",_cached_box(RSPalette.LIGHT_GREEN,22,RSPalette.GREEN,2))
	slide_button.add_theme_stylebox_override("pressed",_cached_box(Color("c3dceb"),22,RSPalette.GREEN,2))
	slide_button.add_theme_stylebox_override("focus",_cached_box(Color.TRANSPARENT,22,RSPalette.CLAY,3))
	slide_button.pressed.connect(func(): activated.emit(room_id,true))
	add_child(slide_button)

func update_actions() -> void:
	if slide_button:
		slide_button.visible = can_walk and can_slide
		if can_slide:
			slide_button.text = "→" if arrow.x > 0.5 else "←" if arrow.x < -0.5 else "↓" if arrow.y > 0.5 else "↑"
		var badge_color := RSPalette.CLAY if hinted and action_kind=="slide" else RSPalette.GREEN
		slide_button.add_theme_stylebox_override("normal",_cached_box(Color("f5fbfe"),22,badge_color,2))
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			slide_button.add_theme_color_override(key,badge_color)
	# 悬浮提示：让"要去哪、要收什么、哪扇门锁着、猫能去哪"一眼可查（昏暗的房间不剧透）。
	if not dimmed:
		var tips := PackedStringArray()
		if is_goal:
			tips.append("出口：把老吴送到这间房")
		elif stamp_index >= 0:
			var item_name: String = ITEM_NAMES.get(stamp_item,stamp_item)
			tips.append("已收集：%s" % item_name if collected else "这里有老吴的遗物：%s，走进即收集" % item_name)
		for d in port_gates:
			var g: Dictionary = port_gates[d]
			if not bool(g["open"]):
				var need_name: String = String(g.get("need",""))
				if need_name != "":
					tips.append("「%s」侧的门锁着，需要遗物：%s（去橘色标记的房间找）" % [["上","右","下","左"][d],need_name])
				else:
					tips.append("「%s」侧的闸门关着——让老吴去踩压板打开" % [["上","右","下","左"][d]])
		for d in tunnel_dirs:
			tips.append("「%s」侧地面有个矮洞：不需要管口对齐，只有老吴能钻" % [["上","右","下","左"][d]])
		if plate_index >= 0:
			if plate_latched or plate_on:
				tips.append("压板已被踩下：对应的闸门开着")
			else:
				tips.append("压板：老吴踩上后，%s" % ("闸门会一直开着" if plate_mode == "latch" else "闸门才打开（它一离开就关）"))
		if cat_here:
			tips.append("老吴在这里：%s" % ("再点一次退出指挥模式" if cat_marked else "点击它进入指挥模式"))
		elif cat_marked:
			tips.append("老吴能跑到这里：点击指挥它过去")
		tooltip_text = "；".join(tips)
	else:
		tooltip_text = ""
	queue_redraw()

func _process(delta: float) -> void:
	# 出口、未收集的遗物、可指挥的老吴和未触发的压板带轻微呼吸动画。
	if is_goal or (stamp_index >= 0 and not collected) or cat_selectable or (plate_index >= 0 and not plate_latched and not plate_on):
		_pulse += delta
		queue_redraw()

func _get_drag_data(_at_position: Vector2) -> Variant:
	if not can_slide:
		return null
	_dragged = true
	var preview := Panel.new()
	preview.position = -size*0.5
	preview.size = size
	preview.modulate.a = 0.88
	preview.add_theme_stylebox_override("panel",_cached_box(RSPalette.TILE,14,RSPalette.GREEN,2))
	var caption := Label.new()
	caption.text = NAMES[room_id]+"\n搬到空位"
	caption.add_theme_font_override("font",font)
	caption.add_theme_font_size_override("font_size",20)
	caption.add_theme_color_override("font_color",RSPalette.GREEN)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.add_child(caption)
	var preview_root := Control.new()
	preview_root.add_child(preview)
	set_drag_preview(preview_root)
	return {"type":"roomshift_room","room_id":room_id}

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		call_deferred("_reset_drag")

func _reset_drag() -> void:
	_dragged = false

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var shadow := _cached_box(Color(0.18, 0.26, 0.34, 0.13), 14)
	draw_style_box(shadow, Rect2(Vector2(0, 6), size))
	var base := RSPalette.TILE
	if is_goal:
		base = Color("e7f6ec")
	elif stamp_index >= 0:
		base = Color("f4eadb")
	if is_hovered() and action_kind != "":
		base = base.lightened(0.035)
	if is_pressed():
		base = base.darkened(0.035)
	var border := Color("a9c8da") if occupied else Color("c9dde8")
	if action_kind != "":
		border = Color("6da3c1")
	if hinted:
		border = RSPalette.CLAY
	draw_style_box(_cached_box(base, 14, border, 3 if hinted or occupied else 1), r)
	# 目标房/收集房的高亮描边：不与提示色抢戏（hinted 时让位）。
	if is_goal and not hinted:
		draw_style_box(_cached_box(Color.TRANSPARENT, 14, RSPalette.GREEN, 3), r.grow(-2))
	elif stamp_index >= 0 and not collected and not hinted and action_kind == "":
		draw_style_box(_cached_box(Color.TRANSPARENT, 14, RSPalette.CLAY, 2), r.grow(-2))
	var center := size * 0.5
	# The routes are a miniature architectural floor plan, not abstract lines.
	for d in 4:
		if ports & RSModel.BITS[d]:
			var end := center + Vector2(RSModel.DIRS[d]) * (size.x * 0.5 - 3)
			draw_line(center, end, RSPalette.PATH, 27, true)
			draw_line(center, end, Color(0.55, 0.68, 0.78, 0.20), 1.0, true)
	draw_circle(center, 19, RSPalette.PATH)
	# Wall segments leave a real opening at every traversable door.
	var inset := 10.0
	var half := size.x * 0.5
	var wall_col := Color("a8b9c5")
	for d in 4:
		var a: Vector2
		var b: Vector2
		match d:
			0: a = Vector2(inset, inset); b = Vector2(size.x-inset, inset)
			1: a = Vector2(size.x-inset, inset); b = Vector2(size.x-inset, size.y-inset)
			2: a = Vector2(inset, size.y-inset); b = Vector2(size.x-inset, size.y-inset)
			3: a = Vector2(inset, inset); b = Vector2(inset, size.y-inset)
		if ports & RSModel.BITS[d]:
			var mid := (a+b)*0.5
			var tangent := (b-a).normalized()
			draw_line(a, mid-tangent*18, wall_col, 2, true)
			draw_line(mid+tangent*18, b, wall_col, 2, true)
			var door := center + Vector2(RSModel.DIRS[d]) * (half-inset)
			var ginfo: Dictionary = port_gates.get(d,{})
			var gate_locked: bool = not ginfo.is_empty() and not bool(ginfo["open"])
			if gate_locked:
				# 锁着的门：门板关闭 + 大锁 + 门内挂出所需遗物的小牌子。
				draw_line(door-tangent*16, door+tangent*16, Color("9a7b55"), 6, true)
				draw_line(door-tangent*16, door+tangent*16, Color("7c5f3e"), 1.5, true)
				_draw_lock(door, RSModel.DIRS[d], RSPalette.CLAY)
				var chip := door - Vector2(RSModel.DIRS[d])*34
				draw_style_box(_cached_box(Color("fdf6ec"),5,RSPalette.CLAY,1.5),Rect2(chip-Vector2(16,14),Vector2(32,28)))
				_draw_need_icon(chip,String(ginfo["need"]),RSPalette.CLAY)
			else:
				draw_line(door-tangent*14, door+tangent*14, Color("4d8aad") if can_walk else Color("b8cbd8"), 4, true)
				if port_gates.has(d):
					_draw_lock(door, RSModel.DIRS[d], RSPalette.GREEN)
				elif port_valves.has(d):
					_draw_valve(door, RSModel.DIRS[d], String(port_valves[d]))
		else:
			draw_line(a, b, wall_col, 2, true)
	# ---- 人猫协作元素 ----
	# 矮洞：墙脚上的地面小洞，不需要管口对齐，只有老吴能钻。
	for d in tunnel_dirs:
		var hole := center + Vector2(RSModel.DIRS[d]) * (half - inset)
		draw_circle(hole, 12, Color("2e3a44"))
		draw_arc(hole, 12, 0, TAU, 24, Color("1a2228"), 2, true)
		draw_circle(hole + Vector2(0, 4), 4, Color("55656f"))
	# 压板：老吴踩上触发机关；踩住型离开就弹回。
	if plate_index >= 0:
		var pp := center + Vector2(0, size.y * 0.5 - 38)
		var active: bool = plate_latched or plate_on
		var pcol: Color = RSPalette.GREEN if active else RSPalette.CLAY
		draw_circle(pp, 20, Color("f7fbf3"))
		draw_arc(pp, 20, 0, TAU, 32, pcol, 2.5, true)
		_draw_paw(pp, pcol)
		if plate_on:
			var on_breath := 0.5 + 0.5 * sin(_pulse * 2.4)
			draw_arc(pp, 24 + on_breath * 3, 0, TAU, 32, Color(RSPalette.GREEN.r, RSPalette.GREEN.g, RSPalette.GREEN.b, 0.45 + 0.25 * on_breath), 2, true)
	# 老吴：橘色小猫，蹲在它所在的房间里。
	if cat_here:
		var cp := center + Vector2(0, size.y * 0.5 - 38)
		if plate_index < 0:
			cp = Vector2(30, size.y - 44)
		_draw_cat(cp)
	elif cat_marked:
		draw_style_box(_cached_box(Color.TRANSPARENT, 14, RSPalette.CLAY, 2), r.grow(-2))
	_draw_furniture()
	if font:
		draw_string(font, Vector2(22, 32), "%02d" % (room_id+1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("6d8799"))
		draw_string(font, Vector2(size.x-64, size.y-22), NAMES[room_id], HORIZONTAL_ALIGNMENT_CENTER, 48, 13, ink)
	if is_goal:
		# 出口标记：细线爪印环 + 门楣标签 + 房间外圈呼吸光环，路线不被遮挡。
		var gp := Vector2(size.x-38, 38)
		draw_arc(gp, 19, 0, TAU, 28, RSPalette.GREEN, 2, true)
		_draw_paw(gp, RSPalette.GREEN)
		if font:
			draw_style_box(_cached_box(RSPalette.GREEN,6),Rect2(Vector2(center.x-26,-9),Vector2(52,20)))
			draw_string(font,Vector2(center.x-26,5),"出 口",HORIZONTAL_ALIGNMENT_CENTER,52,12,Color("f5fbfe"))
		var goal_breath := 0.5 + 0.5*sin(_pulse*2.4)
		draw_arc(center, size.x*0.5+3+goal_breath*4, 0, TAU, 48, Color(RSPalette.GREEN.r,RSPalette.GREEN.g,RSPalette.GREEN.b,0.30+0.20*goal_breath), 3, true)
	if stamp_index >= 0:
		# 遗物标记：细线橘环（未收集）/绿环（已收集），呼吸光环同样画在房间外圈。
		var sp := Vector2(size.x-36, 36)
		var ring := RSPalette.GREEN if collected else RSPalette.CLAY
		draw_arc(sp, 19, 0, TAU, 28, ring, 2, true)
		if not collected:
			var item_breath := 0.5 + 0.5*sin(_pulse*2.4)
			draw_arc(center, size.x*0.5+3+item_breath*4, 0, TAU, 48, Color(RSPalette.CLAY.r,RSPalette.CLAY.g,RSPalette.CLAY.b,0.30+0.20*item_breath), 2, true)
		_draw_stamp_item(sp, base)
	if action_kind != "":
		var badge := center
		if can_walk and can_slide:
			badge.x -= 28
		if occupied:
			badge += Vector2(30, -30)
		var color := RSPalette.CLAY if hinted and (action_kind=="walk" or not can_walk) else RSPalette.GREEN
		if not can_walk:
			draw_circle(badge, 20, Color("f5fbfe"))
			draw_arc(badge, 20, 0, TAU, 32, color, 1.5, true)
			_draw_arrow(badge-arrow*7, arrow, color, 14)
		else:
			_draw_walk_badge(badge,color)
	if has_focus():
		draw_style_box(_cached_box(Color.TRANSPARENT, 14, RSPalette.INK, 2), r.grow(-4))
	if dimmed:
		# 泵房之下：离旅人太远的房间沉进黑暗里，只留下轮廓。
		draw_style_box(_cached_box(Color(0.03, 0.05, 0.08, 0.84), 14), r)
		draw_style_box(_cached_box(Color.TRANSPARENT, 14, Color(0.55, 0.62, 0.70, 0.25), 1), r)

## 老吴：橘色小团，耳朵尾巴一个不少；可指挥时带呼吸光环。
func _draw_cat(p: Vector2) -> void:
	var body := Color("e8954a")
	var dark := Color("c1742f")
	if cat_selectable:
		var breath := 0.5 + 0.5 * sin(_pulse * 2.4)
		draw_arc(p, 17 + breath * 3, 0, TAU, 32, Color(RSPalette.CLAY.r, RSPalette.CLAY.g, RSPalette.CLAY.b, 0.45 + 0.3 * breath), 2, true)
	draw_arc(p + Vector2(14, 4), 8, PI * 0.55, PI * 1.45, 16, dark, 3.5, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -7), p + Vector2(-7, -17), p + Vector2(-1, -10)]), body)
	draw_colored_polygon(PackedVector2Array([p + Vector2(9, -7), p + Vector2(7, -17), p + Vector2(1, -10)]), body)
	draw_circle(p, 12, body)
	draw_circle(p + Vector2(-4, -3), 1.6, Color("3a2c1e"))
	draw_circle(p + Vector2(4, -3), 1.6, Color("3a2c1e"))
	draw_arc(p + Vector2(0, 3), 3.5, 0.3, PI - 0.3, 12, dark, 1.5, true)

func _draw_paw(p: Vector2, color: Color) -> void:
	# A cat's paw marks the room the traveller must reach.
	draw_set_transform(p+Vector2(0,4), 0, Vector2(1.0,0.82))
	draw_circle(Vector2.ZERO, 7.5, color)
	draw_set_transform(Vector2.ZERO)
	for i in 4:
		var angle := -PI*0.5 + (i-1.5)*0.6
		draw_circle(p+Vector2(cos(angle),sin(angle))*9.5, 3.0, color)

## 收集道具的小图标：未收集为暖橘色，收齐后变绿并打勾。
func _draw_stamp_item(p: Vector2, base: Color) -> void:
	var color := RSPalette.GREEN if collected else RSPalette.CLAY
	match stamp_item:
		"bell":
			draw_arc(p+Vector2(0,-10),3,PI,TAU,12,color,2)
			draw_circle(p+Vector2(0,0),8,color)
			draw_style_box(_cached_box(color,1),Rect2(p+Vector2(-10,6),Vector2(20,4)))
			draw_circle(p+Vector2(0,13),2.5,color)
		"fur":
			for i in 3:
				var pts := PackedVector2Array()
				for t in 6:
					pts.append(p+Vector2(-6+i*6+sin(t*1.5)*1.6,8-t*3.0))
				draw_polyline(pts,color,2,true)
		"strip":
			draw_set_transform(p,-0.35,Vector2.ONE)
			draw_style_box(_cached_box(color,4),Rect2(-13,-4,26,8))
			draw_circle(Vector2(13,-2),3,base)
			draw_circle(Vector2(11,2),2.4,base)
			draw_set_transform(Vector2.ZERO)
		"collar":
			var strap := PackedVector2Array([p+Vector2(-11,6),p+Vector2(2,-8),p+Vector2(8,-2),p+Vector2(-5,12)])
			draw_colored_polygon(strap,color)
			draw_circle(p+Vector2(0,-1),2.2,base)
			draw_circle(p+Vector2(-5,5),2.2,base)
			draw_line(p+Vector2(-11,6),p+Vector2(-16,11),color,1.5,true)
			draw_line(p+Vector2(-14,4),p+Vector2(-17,8),color,1.5,true)
		_:
			_draw_paw(p, color)
	if collected:
		draw_line(p+Vector2(-11,8),p+Vector2(-6,13),base,2.5,true)
		draw_line(p+Vector2(-6,13),p+Vector2(9,-7),base,2.5,true)

## 锁门小牌子上的迷你道具图标（约 20px），告诉玩家"缺的是什么"。
func _draw_need_icon(p: Vector2, item: String, color: Color) -> void:
	match item:
		"bell":
			draw_arc(p+Vector2(0,-6),2.2,PI,TAU,10,color,1.5)
			draw_circle(p,5.5,color)
			draw_circle(p+Vector2(0,8),1.8,color)
		"fur":
			for i in 3:
				var pts := PackedVector2Array()
				for t in 4:
					pts.append(p+Vector2(-5+i*5+sin(t*1.5)*1.2,6-t*3.5))
				draw_polyline(pts,color,1.5,true)
		"collar":
			var strap := PackedVector2Array([p+Vector2(-8,5),p+Vector2(1,-6),p+Vector2(6,-1),p+Vector2(-3,8)])
			draw_colored_polygon(strap,color)
		"yarn":
			draw_circle(p,6,color)
			draw_arc(p,6,0.3,2.8,12,Color("fdf6ec"),1.2,true)
			draw_arc(p,4,2.2,5.0,10,Color("fdf6ec"),1.2,true)
		"fish":
			draw_set_transform(p,-0.5,Vector2.ONE)
			draw_style_box(_cached_box(color,6),Rect2(-8,-3,13,6))
			draw_colored_polygon(PackedVector2Array([Vector2(5,0),Vector2(10,-4),Vector2(10,4)]),color)
			draw_set_transform(Vector2.ZERO)
		"strip":
			draw_set_transform(p,-0.35,Vector2.ONE)
			draw_style_box(_cached_box(color,3),Rect2(-9,-3,18,6))
			draw_set_transform(Vector2.ZERO)
		_:
			# 爪印（默认，含 "paw"）
			draw_circle(p+Vector2(0,2),4.5,color)
			for i in 4:
				var angle := -PI*0.5 + (i-1.5)*0.7
				draw_circle(p+Vector2(cos(angle),sin(angle))*6.5,2.0,color)

func _draw_lock(p: Vector2, outward: Vector2, color: Color) -> void:
	# 门洞上的小锁：锁梁朝向管道外侧，捡到钥匙后变绿。
	var angle := Vector2(0,-1).angle_to(outward)
	draw_set_transform(p, angle, Vector2.ONE)
	draw_style_box(_cached_box(Color("f5fbfe"), 3, color, 2), Rect2(-6, -3, 12, 11))
	draw_arc(Vector2(0,-3), 5, PI, TAU, 16, color, 2.5, true)
	draw_set_transform(Vector2.ZERO)

func _draw_valve(p: Vector2, outward: Vector2, mode: String) -> void:
	# 单向阀：箭头指向允许通过的方向（"in"=只进不出，箭头朝房内）。
	var inward := -outward if mode == "in" else outward
	var angle := Vector2(1,0).angle_to(inward)
	var color := RSPalette.CLAY
	draw_set_transform(p, angle, Vector2.ONE)
	draw_line(Vector2(-7,0), Vector2(7,0), color, 2.5, true)
	draw_line(Vector2(7,0), Vector2(2,4), color, 2.5, true)
	draw_line(Vector2(7,0), Vector2(2,-4), color, 2.5, true)
	draw_set_transform(Vector2.ZERO)

func _draw_arrow(p: Vector2, direction: Vector2, col: Color, length: float) -> void:
	var end := p+direction*length
	var tangent := Vector2(-direction.y, direction.x)
	draw_line(p, end, col, 2, true)
	draw_line(end, end-direction*5+tangent*5, col, 2, true)
	draw_line(end, end-direction*5-tangent*5, col, 2, true)

func _draw_walk_badge(center: Vector2, color: Color) -> void:
	# Large contrasting shoe soles read as footsteps even at the smallest window size.
	draw_circle(center+Vector2(0,3),24,Color(0.12,0.20,0.30,0.16))
	draw_circle(center,26,Color("f5fbfe"))
	draw_circle(center,23,color.lightened(0.07) if is_hovered() else color)
	_draw_shoe_print(center+Vector2(-7,-3),-0.22)
	_draw_shoe_print(center+Vector2(7,3),0.22)
	if font:
		draw_style_box(_cached_box(Color("f5fbfe"),5),Rect2(center+Vector2(-22,28),Vector2(44,20)))
		draw_string(font,center+Vector2(-22,43),"走这里",HORIZONTAL_ALIGNMENT_CENTER,44,12,color)

func _draw_shoe_print(origin: Vector2, angle: float) -> void:
	var sole := PackedVector2Array([
		Vector2(-4,-10),Vector2(-1,-12),Vector2(2,-11),Vector2(4,-8),
		Vector2(4,-3),Vector2(2,2),Vector2(-1,3),Vector2(-4,0),Vector2(-5,-5),
	])
	var transformed := PackedVector2Array()
	for point in sole:
		transformed.append(origin+point.rotated(angle))
	draw_colored_polygon(transformed,Color("f5fbfe"))
	draw_set_transform(origin+Vector2(-0.3,7).rotated(angle),angle)
	draw_style_box(_cached_box(Color("f5fbfe"),2),Rect2(-3.8,-2.8,7.6,5.6))
	draw_set_transform(Vector2.ZERO)

func _draw_furniture() -> void:
	var furniture := Color("c7c9b4")
	var edge := Color("979f8a")
	var pos := Vector2(28, size.y-55)
	match room_id % 4:
		0:
			draw_style_box(_cached_box(Color("d6b69d"), 4), Rect2(pos, Vector2(32,20)))
			draw_line(pos+Vector2(5,6),pos+Vector2(27,6),Color("a6856b"),1,true)
			draw_line(pos+Vector2(5,13),pos+Vector2(27,13),Color("a6856b"),1,true)
		1:
			draw_style_box(_cached_box(furniture, 3, edge), Rect2(pos, Vector2(34,18)))
			for i in 5:
				draw_line(pos+Vector2(6+i*5,3),pos+Vector2(6+i*5,15),edge,2,true)
		2:
			draw_circle(pos+Vector2(14,9),13,furniture)
			draw_arc(pos+Vector2(14,9),13,0,TAU,24,edge,1,true)
			draw_circle(pos+Vector2(13,8),4,Color("fff9e9"))
		_:
			draw_style_box(_cached_box(Color("d9bf9a"), 2), Rect2(pos+Vector2(6,11),Vector2(16,12)))
			draw_line(pos+Vector2(14,13),pos+Vector2(14,-6),edge,2,true)
			draw_ellipse_leaf(pos+Vector2(8,4), furniture)
			draw_ellipse_leaf(pos+Vector2(19,-2), edge)

func draw_ellipse_leaf(p: Vector2, color: Color) -> void:
	draw_set_transform(p, -0.5, Vector2(1.35,0.7))
	draw_circle(Vector2.ZERO,7,color)
	draw_set_transform(Vector2.ZERO)
