class_name RSOutro
extends Control

## Level ending story: procedural illustrated beats with typewriter captions.
## Interaction mirrors the opening story: click / space to advance, skip allowed.
signal finished

const TYPE_SPEED := 22.0
const PAPER := Color("f3f0e7")

var pages: Array = []
var level_title := ""
var page := -1
var beat := 0
var typing := false
var closing := false
var font: Font
var title_font: Font
var picture: TextureRect
var scene_control: RSOutroScene
var shade: ColorRect
var caption: Label
var page_label: Label
var hint_label: Label
var skip_button: Button
var stage: Control
var curtain: ColorRect
var transitioning := false
var _type_left := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["SimSun", "Songti SC", "Noto Serif CJK SC", "serif"])
	title_font = serif
	# 所有剧情元素放进同一个舞台容器，方便整体做淡入淡出。
	stage = Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var background := ColorRect.new()
	background.color = Color(0.04, 0.06, 0.07)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(background)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(picture)
	scene_control = RSOutroScene.new()
	scene_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(scene_control)
	if title_font and not level_title.is_empty():
		var header := Label.new()
		header.text = "尾声  ·  %s" % level_title
		header.add_theme_font_override("font", title_font)
		header.add_theme_font_size_override("font_size", 20)
		header.add_theme_color_override("font_color", Color(0.85,0.83,0.76,0.55))
		header.position = Vector2(28,20)
		header.size = Vector2(500,34)
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(header)
	shade = ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.06, 0.78)
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_top = -158
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	caption = Label.new()
	caption.add_theme_font_override("font", font)
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", PAPER)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.anchor_left = 0.06
	caption.anchor_right = 0.94
	caption.anchor_top = 1.0
	caption.anchor_bottom = 1.0
	caption.offset_top = -142
	caption.offset_bottom = -58
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(caption)
	page_label = Label.new()
	page_label.add_theme_font_override("font", font)
	page_label.add_theme_font_size_override("font_size", 14)
	page_label.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76, 0.65))
	page_label.anchor_left = 1.0
	page_label.anchor_right = 1.0
	page_label.anchor_top = 1.0
	page_label.anchor_bottom = 1.0
	page_label.offset_left = -110
	page_label.offset_right = -24
	page_label.offset_top = -52
	page_label.offset_bottom = -28
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(page_label)
	hint_label = Label.new()
	hint_label.text = "点击继续"
	hint_label.add_theme_font_override("font", font)
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76, 0.55))
	hint_label.anchor_left = 0.0
	hint_label.anchor_right = 0.0
	hint_label.anchor_top = 1.0
	hint_label.anchor_bottom = 1.0
	hint_label.offset_left = 24
	hint_label.offset_right = 140
	hint_label.offset_top = -52
	hint_label.offset_bottom = -28
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hint_label)
	skip_button = Button.new()
	skip_button.text = "跳过剧情  »"
	skip_button.add_theme_font_override("font", font)
	skip_button.add_theme_font_size_override("font_size", 15)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		skip_button.add_theme_color_override(key, Color(0.85, 0.83, 0.76))
	skip_button.add_theme_color_override("font_disabled_color", Color(0.85, 0.83, 0.76))
	skip_button.add_theme_stylebox_override("normal", _chip(Color(0.03, 0.05, 0.06, 0.55)))
	skip_button.add_theme_stylebox_override("hover", _chip(Color(0.10, 0.14, 0.16, 0.75)))
	skip_button.add_theme_stylebox_override("pressed", _chip(Color(0.14, 0.18, 0.20, 0.85)))
	skip_button.add_theme_stylebox_override("focus", _chip(Color.TRANSPARENT))
	skip_button.anchor_left = 1.0
	skip_button.anchor_right = 1.0
	skip_button.offset_left = -150
	skip_button.offset_right = -18
	skip_button.offset_top = 18
	skip_button.offset_bottom = 54
	skip_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip_button.pressed.connect(func(): finish())
	stage.add_child(skip_button)
	# 黑场幕布盖在所有剧情元素之上，过渡全程不透明，不会透出底下的游戏画面。
	curtain = ColorRect.new()
	curtain.color = Color(0.04, 0.06, 0.07)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(curtain)
	_next_page()

func _chip(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(9)
	style.set_border_width_all(1)
	style.border_color = Color(0.85, 0.83, 0.76, 0.28)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _next_page() -> void:
	page += 1
	if page >= pages.size():
		finish()
		return
	transitioning = true
	typing = false
	hint_label.visible = false
	var entry: Dictionary = pages[page]
	var tween := create_tween()
	if page == 0:
		# 开场：从黑场缓缓揭开画面。
		_apply_page(entry)
		page_label.text = "%d / %d" % [page + 1, pages.size()]
		tween.tween_property(curtain, "modulate:a", 0.0, 0.6)
	else:
		# 翻页：先压到全黑，换页后再揭开。
		tween.tween_property(curtain, "modulate:a", 1.0, 0.3)
		tween.tween_callback(_swap_page.bind(entry))
		tween.tween_property(curtain, "modulate:a", 0.0, 0.45)
	tween.tween_callback(_page_shown)

func _apply_page(entry: Dictionary) -> void:
	# 优先使用配图（assets/outro），没有配图的页面回退到程序化插画。
	var has_image: bool = entry.has("image") and ResourceLoader.exists(entry["image"])
	scene_control.visible = not has_image
	if has_image:
		picture.texture = load(entry["image"])
	else:
		scene_control.scene_name = entry["scene"]
		scene_control.queue_redraw()
	caption.text = ""

func _swap_page(entry: Dictionary) -> void:
	_apply_page(entry)
	page_label.text = "%d / %d" % [page + 1, pages.size()]

func _page_shown() -> void:
	if closing:
		return
	transitioning = false
	beat = 0
	_show_line()

func _show_line() -> void:
	var lines: Array = pages[page]["lines"]
	caption.text = lines[beat]
	caption.visible_characters = 0
	typing = true
	_type_left = 0.0
	hint_label.visible = false

func _process(delta: float) -> void:
	if not typing:
		return
	_type_left += delta * TYPE_SPEED
	var total := caption.get_total_character_count()
	var shown := mini(int(_type_left), total)
	if shown >= total:
		caption.visible_characters = -1
		typing = false
		hint_label.visible = true
	else:
		caption.visible_characters = shown

func _gui_input(event: InputEvent) -> void:
	if closing or transitioning:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if closing or transitioning or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			finish()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			advance()
		_:
			return
	get_viewport().set_input_as_handled()

func advance() -> void:
	if transitioning:
		return
	if typing:
		typing = false
		caption.visible_characters = -1
		hint_label.visible = true
		return
	var lines: Array = pages[page]["lines"]
	if beat < lines.size() - 1:
		beat += 1
		_show_line()
	else:
		_next_page()

func finish() -> void:
	if closing:
		return
	closing = true
	typing = false
	for node in [picture, scene_control, caption, shade, page_label, hint_label, skip_button]:
		var tween := create_tween()
		tween.tween_property(node, "modulate:a", 0.0, 0.55)
	skip_button.disabled = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var handover := create_tween()
	handover.tween_interval(0.55)
	handover.tween_callback(finished.emit)

## Every ending illustration is drawn in code, matching the game's paper/ink palette.
class RSOutroScene extends Control:
	var scene_name := ""

	const PAPER := Color(0.90, 0.88, 0.82)
	const GROUND := Color(0.60, 0.60, 0.55, 0.30)
	const WALL := Color(0.55, 0.56, 0.50, 0.35)
	const WALL_LIT := Color(0.72, 0.70, 0.60, 0.50)
	const WARM := Color(1.0, 0.86, 0.55)
	const WARM_GLOW := Color(1.0, 0.92, 0.62, 0.10)
	const COAT := Color("b65e40")
	const SKIN := Color("f4d8ad")
	const CAT := Color(0.82, 0.79, 0.70)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		match scene_name:
			"manhole": _manhole(w,h)
			"fork": _fork(w,h)
			"bell_far": _bell_far(w,h)
			"bell_pick": _bell_pick(w,h)
			"fur": _fur(w,h)
			"strip": _strip(w,h)
			"collar": _collar(w,h)
			"light_ahead": _light_ahead(w,h)
			"reunion": _reunion(w,h)
			"descent": _descent(w,h)
			"pump_hall": _pump_hall(w,h)
			"valve_turn": _valve_turn(w,h)
			"gate_slit": _gate_slit(w,h)
			"echo_waves": _echo_waves(w,h)
			"flood_rising": _flood_rising(w,h)

	func _ground(w: float, h: float, ratio: float) -> Vector2:
		var gy := h*ratio
		draw_line(Vector2(0,gy),Vector2(w,gy),GROUND,2)
		for i in 9:
			draw_line(Vector2(w*0.06+i*w*0.10,gy-6),Vector2(w*0.06+i*w*0.10+26,gy-6),Color(0.6,0.6,0.55,0.10),2)
		return Vector2(w*0.5,gy)

	func _paw(center: Vector2, color: Color, s: float = 1.0, rot: float = 0.0) -> void:
		draw_set_transform(center+Vector2(0,4*s).rotated(rot),rot,Vector2(1.0,0.82)*s)
		draw_circle(Vector2.ZERO,7.5,color)
		draw_set_transform(Vector2.ZERO)
		for i in 4:
			var angle := -PI*0.5+(i-1.5)*0.6+rot
			draw_circle(center+Vector2(cos(angle),sin(angle))*9.5*s,3.0*s,color)

	func _bell(center: Vector2, s: float, color: Color) -> void:
		draw_set_transform(center,0,Vector2(s,s))
		draw_arc(Vector2(0,-17),5,PI,TAU,16,color,2.5)
		draw_circle(Vector2.ZERO,14,color)
		draw_rect(Rect2(-17,9,34,5),color)
		draw_circle(Vector2(0,17),3,color)
		draw_set_transform(Vector2.ZERO)

	func _sparkle(p: Vector2, color: Color, s: float = 1.0) -> void:
		draw_line(p+Vector2(-5*s,0),p+Vector2(5*s,0),color,1.6,true)
		draw_line(p+Vector2(0,-5*s),p+Vector2(0,5*s),color,1.6,true)

	## 主人：橘色外套、蹲下伸手的小人。
	func _person(center: Vector2, s: float, reach: float = 1.0) -> void:
		draw_set_transform(center,0,Vector2(s,s))
		draw_line(Vector2(-4,40),Vector2(-16,42),Color("46513f"),8)
		draw_line(Vector2(10,40),Vector2(22,42),Color("46513f"),8)
		draw_style_box(RSPalette.box(COAT,9),Rect2(-13,-8,27,44))
		draw_circle(Vector2(3,-18),10.5,SKIN)
		draw_arc(Vector2(3,-20),10.5,PI,TAU,20,Color("4a5141"),6)
		var hand := Vector2(12+26*reach,-2-10*reach)
		draw_line(Vector2(8,4),hand,COAT,6)
		draw_circle(hand,3.5,SKIN)
		draw_set_transform(Vector2.ZERO)

	## 老吴：腾空扑过来的猫。
	func _cat_leap(center: Vector2, s: float, color: Color) -> void:
		draw_set_transform(center,0.12,Vector2(1.35,0.78)*s)
		draw_circle(Vector2.ZERO,15,color)
		draw_set_transform(Vector2.ZERO)
		var head := center+Vector2(-22*s,-8*s)
		draw_circle(head,10*s,color)
		for ear_x in [-8.0,-2.0]:
			var base := head+Vector2(ear_x*s,-7*s)
			draw_colored_polygon(PackedVector2Array([base,base+Vector2(2*s,-8*s),base+Vector2(6*s,-4*s)]),color)
		draw_line(center+Vector2(14*s,2*s),center+Vector2(30*s,-8*s),color,4*s,true)
		for i in 3:
			draw_line(center+Vector2(28*s+i*10*s,-14*s+i*4*s),center+Vector2(42*s+i*10*s,-18*s+i*4*s),Color(0.82,0.79,0.70,0.30-0.07*i),2,true)

	## 第二幕：铁梯下潜。越往下越黑，底部是水声。
	func _descent(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.30)
		for i in 7:
			var y := h*0.34+i*46
			draw_line(c+Vector2(-34,y),c+Vector2(-34,y+46),Color(0.35,0.33,0.30),5)
			draw_line(c+Vector2(34,y),c+Vector2(34,y+46),Color(0.35,0.33,0.30),5)
			draw_line(c+Vector2(-34,y),c+Vector2(34,y),Color(0.42,0.40,0.36),4)
		draw_colored_polygon(PackedVector2Array([Vector2(0,h*0.62),Vector2(w,h*0.62),Vector2(w,h),Vector2(0,h)]),Color(0.0,0.01,0.02,0.55))
		var wy := h*0.86
		for i in 5:
			draw_arc(Vector2(w*0.2+i*w*0.16,wy),16,PI,TAU,16,Color(0.5,0.62,0.70,0.35-0.05*i),2)
		_person(c+Vector2(0,44),0.8,0.3)
		for i in 4:
			_paw(c+Vector2(-84+(i%2)*26,h*0.52+i*26),Color(0.9,0.88,0.8,0.7-0.12*i),0.8)

	## 泵房大厅：大齿轮 + 横管，橘猫影子一闪而过。
	func _pump_hall(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.52)
		for g in [[Vector2(-90,-30),70.0,10],[Vector2(60,10),46.0,8]]:
			var p: Vector2 = c+(g[0] as Vector2)
			var r: float = g[1]
			draw_circle(p,r,Color(0.16,0.18,0.16))
			draw_arc(p,r,0,TAU,40,Color(0.5,0.48,0.42),6)
			for i in int(g[2]):
				var a := TAU*i/int(g[2])
				var dir := Vector2(cos(a),sin(a))
				draw_line(p+dir*r,p+dir*(r+10),Color(0.5,0.48,0.42),5)
			draw_circle(p,10,Color(0.30,0.28,0.24))
		draw_line(Vector2(0,h*0.82),Vector2(w,h*0.82),GROUND,2)
		draw_line(Vector2(0,h*0.18),Vector2(w,h*0.18),Color(0.40,0.44,0.40),10)
		draw_line(Vector2(w*0.12,h*0.18),Vector2(w*0.12,h*0.42),Color(0.40,0.44,0.40),8)
		draw_line(Vector2(w*0.88,h*0.18),Vector2(w*0.88,h*0.5),Color(0.40,0.44,0.40),8)
		var cat := c+Vector2(170,h*0.24)
		draw_circle(cat,13,Color(0.75,0.55,0.35,0.9))
		draw_line(cat+Vector2(13,0),cat+Vector2(38,-4),Color(0.75,0.55,0.35,0.9),3,true)

	## 单向阀：阀轮与一只指向深处的箭头。
	func _valve_turn(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.48)
		draw_line(Vector2(0,c.y),Vector2(w,c.y),Color(0.42,0.46,0.42),22)
		draw_line(Vector2(0,c.y-11),Vector2(w,c.y-11),Color(0.55,0.58,0.52),3)
		draw_line(Vector2(0,c.y+11),Vector2(w,c.y+11),Color(0.55,0.58,0.52),3)
		draw_circle(c,34,Color(0.16,0.18,0.16))
		draw_arc(c,34,0,TAU,32,WARM,5)
		draw_line(c+Vector2(-24,-24),c+Vector2(24,24),WARM,4)
		draw_line(c+Vector2(-24,24),c+Vector2(24,-24),WARM,4)
		var tip := c+Vector2(130,0)
		draw_line(c+Vector2(60,0),tip,WARM,6)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-16,-12),tip+Vector2(-16,12)]),WARM)
		_ground(w,h,0.86)

	## 道具门：锁着的窄缝，上方挂着所需的铃铛。
	func _gate_slit(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.46)
		draw_rect(Rect2(c+Vector2(-160,-120),Vector2(320,240)),Color(0.10,0.12,0.10),false,4)
		draw_line(c+Vector2(-160,0),c+Vector2(-30,0),Color(0.45,0.42,0.36),3)
		draw_line(c+Vector2(30,0),c+Vector2(160,0),Color(0.45,0.42,0.36),3)
		draw_rect(Rect2(c+Vector2(-16,-10),Vector2(32,26)),Color(0.55,0.45,0.25))
		draw_arc(c+Vector2(0,-14),10,PI,TAU,16,Color(0.55,0.45,0.25),4)
		_bell(c+Vector2(0,-64),0.5,WARM)
		_ground(w,h,0.84)

	## 回声：昏暗里一圈圈荡开的喵声。
	func _echo_waves(w: float, h: float) -> void:
		_ground(w,h,0.80)
		var c := Vector2(w*0.5,h*0.48)
		draw_circle(c,16,Color(0.75,0.55,0.35,0.9))
		for i in 2:
			draw_circle(c+Vector2(-4-i*2,-6-i*3),4.5,Color(0.05,0.06,0.05,0.9))
		for i in 5:
			draw_arc(c,28+i*40,PI*0.9,PI*2.1,32,Color(1,0.88,0.6,0.30-0.05*i),2)

	## 水声：水位逼近横管，橘猫在管上探路。
	func _flood_rising(w: float, h: float) -> void:
		var wy := h*0.66
		draw_line(Vector2(0,wy),Vector2(w,wy),Color(0.5,0.62,0.70),3)
		draw_colored_polygon(PackedVector2Array([Vector2(0,wy),Vector2(w,wy),Vector2(w,h),Vector2(0,h)]),Color(0.20,0.30,0.36,0.35))
		for i in 6:
			draw_arc(Vector2(w*(0.1+0.16*i),wy+8+((i%2)*6)),14,PI,TAU,16,Color(0.6,0.72,0.8,0.3),2)
		draw_line(Vector2(w*0.3,h*0.2),Vector2(w*0.3,wy),Color(0.42,0.46,0.42),12)
		draw_line(Vector2(w*0.7,h*0.28),Vector2(w*0.7,wy),Color(0.42,0.46,0.42),12)
		var cat := Vector2(w*0.5,wy-16)
		draw_circle(cat,12,Color(0.75,0.55,0.35))
		draw_line(cat+Vector2(12,0),cat+Vector2(30,-4),Color(0.75,0.55,0.35),3,true)

	func _manhole(w: float, h: float) -> void:
		var c := _ground(w,h,0.55)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-320,-210),c+Vector2(-170,-250),c+Vector2(70,6),c+Vector2(-90,16)]),Color(1,0.95,0.78,0.09))
		draw_set_transform(c,0,Vector2(1.5,0.55))
		draw_circle(Vector2.ZERO,74,Color(0.01,0.02,0.03))
		draw_arc(Vector2.ZERO,74,0,TAU,48,Color(0.45,0.45,0.40),7)
		draw_set_transform(Vector2.ZERO)
		for i in 4:
			var y := 26+i*34
			draw_line(c+Vector2(-20,y),c+Vector2(20,y),Color(0.5,0.5,0.45,0.55-0.1*i),4)
		for i in 5:
			_paw(c+Vector2(-12+(i%2)*30,14+i*44),Color(0.9,0.88,0.8,0.80-0.12*i),0.9)

	func _fork(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.72)
		draw_line(c+Vector2(-50,110),c+Vector2(-280,-160),WALL,3)
		draw_line(c+Vector2(50,110),c+Vector2(-40,-160),WALL,3)
		draw_line(c+Vector2(-50,110),c+Vector2(200,-170),WALL_LIT,3)
		draw_line(c+Vector2(50,110),c+Vector2(400,-120),WALL_LIT,3)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-40,90),c+Vector2(180,-150),c+Vector2(380,-115),c+Vector2(40,90)]),Color(1,0.95,0.78,0.07))
		var dir := Vector2(1,-0.62).normalized()
		var perp := Vector2(-dir.y,dir.x)
		for i in 5:
			var p := c+dir*(40+i*54)
			_paw(p+perp*((i%2)*14-7),Color(0.9,0.88,0.8,0.78-0.08*i),0.9,dir.angle()+PI*0.5)

	func _bell_far(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.40)
		for i in 4:
			draw_arc(c,26+i*44,0,TAU,48,Color(1,0.88,0.6,0.30-0.06*i),2)
		_bell(c,0.42,WARM)
		_ground(w,h,0.82)

	func _bell_pick(w: float, h: float) -> void:
		var c := _ground(w,h,0.62)
		var bell := c+Vector2(0,-30)
		draw_set_transform(bell,0.22,Vector2.ONE)
		_bell(Vector2.ZERO,1.35,WARM)
		draw_set_transform(Vector2.ZERO)
		draw_line(bell+Vector2(-18,-26),bell+Vector2(-52,-58),Color(0.65,0.60,0.50),3)
		draw_line(bell+Vector2(18,-26),bell+Vector2(44,-62),Color(0.65,0.60,0.50),3)
		for i in 4:
			draw_line(bell+Vector2(-52,-58)+Vector2(i*4,i*2),bell+Vector2(-60,-66)+Vector2(i*6,i*4),Color(0.65,0.60,0.50,0.7),2)
		_sparkle(c+Vector2(-90,-40),Color(1,0.95,0.8,0.8))
		_sparkle(c+Vector2(95,-60),Color(1,0.95,0.8,0.6),0.8)
		_sparkle(c+Vector2(70,-10),Color(1,0.95,0.8,0.5),0.6)

	func _fur(w: float, h: float) -> void:
		var c := _ground(w,h,0.60)
		var tuft := c+Vector2(-90,-14)
		for i in 3:
			var pts := PackedVector2Array()
			for t in 7:
				pts.append(tuft+Vector2(-7+i*7+sin(t*1.4)*2.0,10-t*3.4))
			draw_polyline(pts,PAPER,2,true)
		for i in 4:
			var angle: float = [-0.5,0.4,-1.2,2.2][i]
			_paw(c+Vector2(30+i*52,-8+sin(i*2.1)*16),Color(0.9,0.88,0.8,0.75-0.06*i),0.85,angle)
		draw_line(c+Vector2(20,20),c+Vector2(150,4),Color(0.9,0.88,0.8,0.35),3,true)

	func _strip(w: float, h: float) -> void:
		var c := _ground(w,h,0.62)
		var stick := c+Vector2(-20,-16)
		draw_set_transform(stick,-0.30,Vector2.ONE)
		draw_style_box(RSPalette.box(Color("d9a441"),4),Rect2(-16,-5,32,10))
		draw_style_box(RSPalette.box(Color("c08a30"),4),Rect2(-16,-5,10,10))
		draw_circle(Vector2(15,-2),3.4,Color(0.06,0.09,0.08))
		draw_circle(Vector2(12,2),2.8,Color(0.06,0.09,0.08))
		draw_circle(Vector2(16,2),2.6,Color(0.06,0.09,0.08))
		draw_set_transform(Vector2.ZERO)
		for crumb in [Vector2(26,-30),Vector2(34,-22),Vector2(20,-36)]:
			draw_circle(stick+crumb,1.8,Color("d9a441",0.8))
		_paw(c+Vector2(110,-12),Color(0.9,0.88,0.8,0.7),0.9,-0.3)

	func _collar(w: float, h: float) -> void:
		var cx := w*0.5
		draw_rect(Rect2(cx-210,30,150,h-130),Color(0.10,0.12,0.11))
		draw_rect(Rect2(cx+60,30,150,h-130),Color(0.10,0.12,0.11))
		draw_line(Vector2(cx-60,30),Vector2(cx-60,h-100),Color(0.30,0.32,0.28),4)
		draw_line(Vector2(cx+60,30),Vector2(cx+60,h-100),Color(0.30,0.32,0.28),4)
		var glow := Vector2(cx+150,h*0.42)
		for i in 6:
			draw_circle(glow,30+i*40,Color(1,0.85,0.5,0.06))
		var strap := PackedVector2Array([Vector2(cx-52,70),Vector2(cx+16,-40),Vector2(cx+34,-28),Vector2(cx-34,86)])
		draw_colored_polygon(strap,Color("6e5138"))
		draw_set_transform(Vector2(cx-8,14),-0.62,Vector2.ONE)
		draw_style_box(RSPalette.box(Color("543d2a"),3),Rect2(-10,-6,20,12))
		draw_set_transform(Vector2.ZERO)
		draw_circle(Vector2(cx+2,16),3,Color(0.10,0.12,0.11))
		draw_circle(Vector2(cx-12,34),3,Color(0.10,0.12,0.11))
		for i in 4:
			draw_line(Vector2(cx-52,70),Vector2(cx-52,-6-i*7),Color("6e5138",0.8),2)

	func _light_ahead(w: float, h: float) -> void:
		var c := Vector2(w*0.5,h*0.38)
		for i in 6:
			draw_circle(c,30+i*46,WARM_GLOW)
		draw_line(c+Vector2(0,-h*0.34),c+Vector2(0,-40),Color(0.6,0.6,0.55,0.5),3)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-30,-40),c+Vector2(30,-40),c+Vector2(14,-6),c+Vector2(-14,-6)]),Color(0.85,0.75,0.52))
		draw_circle(c+Vector2(0,-2),7,WARM)
		var cat := c+Vector2(0,150)
		_cat_sit(cat,1.6,Color(0.10,0.12,0.10))
		_ground(w,h,0.85)

	func _cat_sit(center: Vector2, s: float, color: Color) -> void:
		draw_set_transform(center,0,Vector2(s,s))
		draw_circle(Vector2(0,14),24,color)
		draw_circle(Vector2(0,-22),15,color)
		for side in [-1.0,1.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(side*12,-32),Vector2(side*16,-46),Vector2(side*4,-38)]),color)
		var tail := PackedVector2Array()
		for t in 8:
			tail.append(Vector2(22-t*1.2,30-sin(t*0.8)*10-t*2.4))
		draw_polyline(tail,color,5,true)
		draw_set_transform(Vector2.ZERO)

	func _reunion(w: float, h: float) -> void:
		var c := _ground(w,h,0.66)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-380,-230),c+Vector2(-420,-260),c+Vector2(-60,10),c+Vector2(-140,20)]),Color(1,0.95,0.78,0.07))
		_person(c+Vector2(-110,-56),1.5,1.0)
		_cat_leap(c+Vector2(30,-120),1.5,CAT)
		for i in 3:
			_sparkle(c+Vector2(-30+i*40,-190-i*8),Color(1,0.95,0.8,0.6),0.7)
