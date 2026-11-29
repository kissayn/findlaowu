class_name RSIntro
extends Control

## Opening story: four illustrated pages, typewriter captions, click to advance.
signal finished

const PAGES := [
	{"image": "res://assets/intro/page1.png", "lines": ["老吴？咪咪？你去哪里了？"]},
	{"image": "res://assets/intro/page2.png", "lines": ["！老吴！你掉进去了吗？！"]},
	{"image": "res://assets/intro/page3.png", "lines": ["……这地方哪来这么多管子！"]},
	{"image": "res://assets/intro/page4.png", "lines": ["老吴你又乱跑！！！", "好吧！我来救你了！"]},
]
const TYPE_SPEED := 22.0
const PAPER := Color("f3f0e7")
const CLAY := Color("ae583c")

var page := -1
var beat := 0
var typing := false
var closing := false
var font: Font
var title_font: Font
var picture: TextureRect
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
	# A dark band along the bottom keeps the caption readable on any artwork.
	shade = ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.06, 0.78)
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 0
	shade.offset_right = 0
	shade.offset_top = -158
	shade.offset_bottom = 0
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
	if page >= PAGES.size():
		finish()
		return
	transitioning = true
	typing = false
	hint_label.visible = false
	var entry: Dictionary = PAGES[page]
	var texture: Texture2D = load(entry["image"])
	var tween := create_tween()
	if page == 0:
		# 开场：从黑场缓缓揭开画面。
		picture.texture = texture
		page_label.text = "%d / %d" % [page + 1, PAGES.size()]
		tween.tween_property(curtain, "modulate:a", 0.0, 0.6)
	else:
		# 翻页：先压到全黑，换页后再揭开。
		tween.tween_property(curtain, "modulate:a", 1.0, 0.3)
		tween.tween_callback(_swap_page.bind(texture))
		tween.tween_property(curtain, "modulate:a", 0.0, 0.45)
	tween.tween_callback(_page_shown)

func _swap_page(texture: Texture2D) -> void:
	picture.texture = texture
	caption.text = ""
	page_label.text = "%d / %d" % [page + 1, PAGES.size()]

func _page_shown() -> void:
	if closing:
		return
	transitioning = false
	beat = 0
	_show_line()

func _show_line() -> void:
	var lines: Array = PAGES[page]["lines"]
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
	var lines: Array = PAGES[page]["lines"]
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
	# Withdraw the artwork into the black screen, then hand over to the game.
	for node in [picture, caption, shade, page_label, hint_label, skip_button]:
		var tween := create_tween()
		tween.tween_property(node, "modulate:a", 0.0, 0.55)
	skip_button.disabled = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var handover := create_tween()
	handover.tween_interval(0.55)
	handover.tween_callback(finished.emit)
