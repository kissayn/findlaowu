extends Control

const SAVE_PATH := "user://roomshift.cfg"
var levels := RSLevels.all()
var level_index := 0
var state: Dictionary
var history: Array = []
var steps := 0
var walks := 0
var slides := 0
var completed: Array = []
var best: Dictionary = {}
var sound_on := true
var motion_on := true
var font: Font
var title_font: Font
var board: RSBoard
var lbl_index: Label
var lbl_title: Label
var lbl_intro: Label
var lbl_note: Label
var lbl_steps: Label
var lbl_breakdown: Label
var lbl_feedback: Label
var lbl_stamps: Label
var lbl_hint: Label
var undo_button: Button
var hint_button: Button
var sound_button: Button
var motion_button: Button
var next_button: Button
var delete_button: Button
var delete_armed := false
var solver: RSModel.Solver
var hint_action: Dictionary = {}
var hinted_room := -1
var feedback_left := 0.0
var modal: Control
var modal_return_focus: Control
var stage_buttons: Array[Button] = []
var sfx: AudioStreamPlayer
var is_won := false
var ui_root: Control
var help_button: Button
var save_enabled := true
var intro_seen := false
var intro: RSIntro
var _state_revision := 0

func _ready() -> void:
	_setup_fonts()
	_load_save()
	sfx = AudioStreamPlayer.new()
	add_child(sfx)
	_build_ui()
	load_level(level_index)
	if save_enabled and not intro_seen:
		_show_intro()

func _show_intro() -> void:
	intro = RSIntro.new()
	intro.font = font
	# The walking avatar draws at z_index 5; raise the story above every game element.
	intro.z_index = 100
	add_child(intro)
	intro.finished.connect(_on_intro_finished)

func _on_intro_finished() -> void:
	if intro == null:
		return
	intro.queue_free()
	intro = null
	intro_seen = true
	_save()
	feedback("帮主人搬动管道，把老吴找回来。")
	# Continue the handover: the black screen lifts and the little house appears.
	var curtain := ColorRect.new()
	curtain.color = Color(0.04, 0.06, 0.07)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.z_index = 40
	add_child(curtain)
	var tween := create_tween()
	tween.tween_interval(0.15)
	tween.tween_property(curtain, "modulate:a", 0.0, 0.8)
	tween.tween_callback(curtain.queue_free)

func _setup_fonts() -> void:
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	font = system
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["SimSun", "Songti SC", "Noto Serif CJK SC", "serif"])
	title_font = serif
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	theme.set_stylebox("panel", "TooltipPanel", RSPalette.box(Color("fffdf6"),8,RSPalette.LINE))
	theme.set_color("font_color", "TooltipLabel", RSPalette.INK)
	self.theme = theme

func _label(text: String, rect: Rect2, size_px: int = 18, color: Color = RSPalette.INK, parent: Node = null, serif: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_override("font", title_font if serif else font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	(parent if parent != null else ui_root).add_child(label)
	return label

func _button(text: String, rect: Rect2, callback: Callable, parent: Node = null, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("fffdf6") if primary else RSPalette.INK)
	button.add_theme_color_override("font_hover_color", Color("fffdf6") if primary else RSPalette.INK)
	button.add_theme_color_override("font_pressed_color", Color("fffdf6") if primary else RSPalette.INK)
	button.add_theme_color_override("font_focus_color", Color("fffdf6") if primary else RSPalette.INK)
	button.add_theme_color_override("font_disabled_color", Color("92998c"))
	button.add_theme_stylebox_override("normal",RSPalette.box(RSPalette.GREEN if primary else Color("f9f7ef"),9,RSPalette.GREEN if primary else RSPalette.LINE))
	button.add_theme_stylebox_override("hover",RSPalette.box(Color("47725c") if primary else Color("e9eddf"),9,Color("8ca184")))
	button.add_theme_stylebox_override("pressed",RSPalette.box(Color("2a513e") if primary else Color("dbe4d0"),9,RSPalette.GREEN))
	button.add_theme_stylebox_override("disabled",RSPalette.box(Color("e7e7dd"),9,Color("d8dace")))
	button.add_theme_stylebox_override("focus",RSPalette.box(Color.TRANSPARENT,9,RSPalette.CLAY,3))
	button.pressed.connect(callback)
	(parent if parent != null else ui_root).add_child(button)
	return button

func _build_ui() -> void:
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)
	_label("折 间",Rect2(112,47,210,59),40,RSPalette.INK,null,true)
	_label("ROOMSHIFT  /  一座会移动的小屋",Rect2(114,104,420,26),13,RSPalette.MUTED)
	_button("关卡手册  ↗",Rect2(981,66,140,48),open_levels)
	help_button = _button("玩法  ?",Rect2(1133,66,112,48),open_help)
	sound_button = _button("声音  开",Rect2(1257,66,119,48),toggle_sound)
	sound_button.tooltip_text = "切换轻量操作音效（M）"

	lbl_index = _label("",Rect2(64,201,300,25),13,RSPalette.GREEN)
	lbl_title = _label("",Rect2(60,244,335,69),35,RSPalette.INK,null,true)
	lbl_intro = _label("",Rect2(64,327,310,86),20,RSPalette.MUTED)
	lbl_intro.add_theme_constant_override("line_spacing",10)
	_label("这一关",Rect2(64,456,250,28),14,RSPalette.GREEN)
	lbl_note = _label("",Rect2(64,498,285,132),17,RSPalette.INK)
	lbl_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	undo_button = _button("↶  撤销一步",Rect2(64,663,285,52),undo)
	undo_button.tooltip_text = "撤销任意一步（Z / Ctrl+Z）"
	_button("重新整理  R",Rect2(64,729,285,48),restart)
	hint_button = _button("给我一点提示",Rect2(64,791,285,48),request_hint)
	hint_button.tooltip_text = "根据当前局面寻找下一步（H）"

	_label("点脚印就走，点箭头就搬。",Rect2(428,187,630,32),20,RSPalette.INK)
	_label("房间也可以直接拖向空位。",Rect2(428,221,630,25),14,RSPalette.MUTED)
	board = RSBoard.new()
	board.position = Vector2(422,266)
	board.size = Vector2(632,632)
	board.font = font
	board.room_pressed.connect(on_room_pressed)
	board.room_dragged.connect(func(room_id: int): on_room_pressed(room_id,true))
	ui_root.add_child(board)

	_label("这次的小旅行",Rect2(1110,203,265,28),14,RSPalette.GREEN)
	lbl_steps = _label("0",Rect2(1106,245,180,91),66,RSPalette.INK,null,true)
	_label("步",Rect2(1264,286,60,28),16,RSPalette.MUTED)
	lbl_breakdown = _label("行走 0  /  搬房 0",Rect2(1110,350,265,28),15,RSPalette.MUTED)
	_label("老吴的踪迹",Rect2(1110,432,265,28),14,RSPalette.GREEN)
	lbl_stamps = _label("",Rect2(1110,476,265,64),18,RSPalette.INK)
	_label("记住三件小事",Rect2(1110,610,265,28),14,RSPalette.GREEN)
	_label("01   门口对齐，才能通过。\n\n02   房间只搬进相邻空位。\n\n03   脚下的房间，不能搬。",Rect2(1110,654,275,157),16,RSPalette.INK)
	motion_button = _button("动画  开",Rect2(1110,847,125,44),toggle_motion)
	motion_button.tooltip_text = "减少动态效果"
	_label("慢慢想，随时撤销。",Rect2(1110,820,265,24),13,RSPalette.MUTED)

	lbl_feedback = _label("",Rect2(422,915,635,28),15,RSPalette.GREEN)
	_label("方向键行走   ·   Z 撤销   ·   H 提示",Rect2(64,916,340,25),12,RSPalette.MUTED)
	_label("A LITTLE HOUSE, REARRANGED.",Rect2(1100,917,276,24),11,RSPalette.MUTED)

func _draw() -> void:
	draw_rect(Rect2(0,0,1440,960),RSPalette.PAPER)
	# Quiet graph paper gives the whole screen a tangible architectural scale.
	for x in range(16,1440,24):
		for y in range(16,960,24):
			draw_circle(Vector2(x,y),0.65,Color(0.36,0.42,0.32,0.09))
	draw_line(Vector2(64,158),Vector2(1376,158),RSPalette.LINE,1,true)
	draw_line(Vector2(64,440),Vector2(349,440),RSPalette.LINE,1,true)
	draw_line(Vector2(1110,403),Vector2(1376,403),RSPalette.LINE,1,true)
	draw_line(Vector2(1110,580),Vector2(1376,580),RSPalette.LINE,1,true)
	# A tiny modular building as the wordmark.
	for pos in [Vector2(64,65),Vector2(84,65),Vector2(64,85)]:
		draw_style_box(RSPalette.box(Color.TRANSPARENT,2,RSPalette.GREEN,2),Rect2(pos,Vector2(15,15)))
	draw_line(Vector2(85,92),Vector2(100,92),RSPalette.CLAY,2,true)
	draw_line(Vector2(95,87),Vector2(100,92),RSPalette.CLAY,2,true)
	draw_line(Vector2(95,97),Vector2(100,92),RSPalette.CLAY,2,true)
	if font:
		for i in 3:
			draw_string(font,Vector2(450+i*196+85,257),["A","B","C"][i],HORIZONTAL_ALIGNMENT_CENTER,20,11,RSPalette.MUTED)
			draw_string(font,Vector2(401,294+i*196+98),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,18,11,RSPalette.MUTED)

func load_level(index: int) -> void:
	_state_revision += 1
	close_modal()
	level_index = clampi(index,0,levels.size()-1)
	state = RSModel.initial(levels[level_index])
	history.clear()
	steps = 0
	walks = 0
	slides = 0
	is_won = false
	_clear_hint()
	_refresh(false,true)
	_save()

func _refresh(animate: bool = false, reset_avatar: bool = false) -> void:
	var level: Dictionary = levels[level_index]
	lbl_index.text = "第 %02d / %02d 关    ·    %s" % [level_index+1,levels.size(),level["chapter"]]
	lbl_title.text = level["title"]
	lbl_intro.text = level["intro"]
	lbl_note.text = level["note"]
	lbl_steps.text = "%02d" % steps
	lbl_breakdown.text = "行走 %d  /  搬房 %d" % [walks,slides]
	undo_button.disabled = history.is_empty()
	sound_button.text = "声音  开" if sound_on else "声音  关"
	motion_button.text = "动画  开" if motion_on else "动画  关"
	board.motion = motion_on
	board.hinted_room = hinted_room
	board.hinted_kind = hint_action.get("kind","")
	board.configure(level,state,animate,reset_avatar)
	var stamp_count: int = level["stamps"].size()
	if stamp_count == 0:
		lbl_stamps.text = "这一关，直接往深处走。"
	else:
		var labels: Array = []
		for i in stamp_count:
			labels.append(("✓  " if int(state["stamps"]) & (1<<i) else "○  ") + RSRoomTile.NAMES[level["stamps"][i]])
		lbl_stamps.text = "   ".join(labels)+"\n找齐老吴的踪迹，再往深处走。"
	if hinted_room < 0 and feedback_left <= 0:
		lbl_feedback.text = "点击房间：能走就走，能搬就搬。两者都能时，点箭头或拖动来搬房。"
	hint_button.text = "正在想一想…" if solver else "给我一点提示"
	hint_button.disabled = solver != null or is_won
	queue_redraw()

func on_room_pressed(room_id: int, slide_only: bool = false) -> void:
	if modal != null or is_won:
		return
	var index: int = state["cells"].find(room_id)
	var available := RSModel.actions(levels[level_index],state)
	# Clicking a room prefers walking. Its arrow and drag gesture always mean slide.
	for kind in (["slide"] if slide_only else ["walk","slide"]):
		for action in available:
			var target: int = action["to"] if kind=="walk" else action["from"]
			if action["kind"]==kind and target==index:
				perform(action)
				return
	if index == state["player"]:
		feedback("你正站在这里。先走到别的房间，才能搬动它。")
	elif slide_only:
		feedback("只有空位旁边的房间才能搬动，而且脚下的房间不能搬。")
	else:
		feedback("这里暂时不能走也不能搬。看看门口是否对齐，或房间是否挨着空位。")
	_play_tone(220,0.07,0.045)

func perform(action: Dictionary) -> void:
	if is_won or modal != null:
		return
	# Validate the action at the boundary, including hints and keyboard input.
	if not action in RSModel.actions(levels[level_index],state):
		return
	_state_revision += 1
	history.append({"state":state.duplicate(true),"steps":steps,"walks":walks,"slides":slides})
	var old_stamps: int = state["stamps"]
	state = RSModel.apply_action(levels[level_index],state,action)
	steps += 1
	if action["kind"] == "walk":
		walks += 1
	else:
		slides += 1
	_clear_hint()
	if level_index == 0 and action["kind"] == "slide" and action["to"] == 7 and state["cells"][7] == levels[0]["goal"]:
		feedback("路接好了。现在点击脚印，走进出口。")
	elif int(state["stamps"]) != old_stamps:
		feedback("又发现一处老吴留下的痕迹。")
		_play_tone(784,0.19,0.09)
	elif state["cells"][state["player"]] == levels[level_index]["goal"] and not RSModel.won(levels[level_index],state):
		feedback("到深处了，但老吴的踪迹还没找齐。可以继续走出去。")
	else:
		feedback_left = 0
		_play_tone(360 if action["kind"]=="slide" else 560,0.09,0.055)
	_refresh(true)
	if RSModel.won(levels[level_index],state):
		is_won = true
		if not level_index in completed:
			completed.append(level_index)
		var previous: int = int(best.get(str(level_index),9999))
		best[str(level_index)] = mini(previous,steps)
		_save()
		_play_tone(880,0.5,0.075)
		_show_win_after_arrival(_state_revision)

func _show_win_after_arrival(revision: int) -> void:
	if board.avatar.walking:
		await board.avatar.settled
	if revision == _state_revision and is_won and modal == null:
		show_win()

func undo() -> void:
	if history.is_empty():
		return
	_state_revision += 1
	close_modal()
	var entry: Dictionary = history.pop_back()
	state = entry["state"]
	steps = entry["steps"]
	walks = entry["walks"]
	slides = entry["slides"]
	is_won = false
	_clear_hint()
	feedback("退回一步。换个想法，再试试。")
	_refresh(true,true)
	_play_tone(400,0.09,0.05)

func restart() -> void:
	load_level(level_index)
	feedback("房间回到最初的样子了。")

func _clear_hint() -> void:
	solver = null
	hint_action = {}
	hinted_room = -1

func request_hint() -> void:
	if solver != null or is_won:
		return
	solver = RSModel.Solver.new()
	solver.begin(levels[level_index],state)
	feedback("让我看看现在的房间，找一条通往出口的路。",30)
	_refresh(false)

func _process(delta: float) -> void:
	if feedback_left > 0:
		feedback_left -= delta
		if feedback_left <= 0 and hinted_room < 0:
			_refresh(false)
	if solver != null:
		# Keep search within a small frame budget so the UI remains responsive.
		var start := Time.get_ticks_usec()
		while not solver.done and Time.get_ticks_usec()-start < 4500:
			solver.advance(40)
		if solver.done:
			if solver.found and not solver.solution.is_empty():
				hint_action = solver.solution[0]
				var kind: String = hint_action["kind"]
				var target: int = hint_action["to"] if kind=="walk" else hint_action["from"]
				hinted_room = state["cells"][target]
				var instruction := "点击脚印，走进" if kind=="walk" else "点击箭头或拖动，搬走"
				feedback("%s橘色描边的「%s」。" % [instruction,RSRoomTile.NAMES[hinted_room]],30)
			elif solver.exhausted:
				feedback("这个局面有些复杂。可以撤销几步，再让我想想。",8)
			else:
				feedback("当前局面没有通路了。试试撤销，或重新整理。",8)
			solver = null
			_refresh(false)

func feedback(message: String, seconds: float = 5.0) -> void:
	feedback_left = seconds
	lbl_feedback.text = message

func _input(event: InputEvent) -> void:
	if intro != null:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_ESCAPE:
		if modal:
			close_modal()
		else:
			open_help()
		get_viewport().set_input_as_handled()
		return
	if modal != null:
		return
	match key:
		KEY_Z, KEY_BACKSPACE:
			undo()
		KEY_R:
			restart()
		KEY_H:
			request_hint()
		KEY_M:
			toggle_sound()
		KEY_ENTER, KEY_KP_ENTER:
			var focused := get_viewport().gui_get_focus_owner()
			if event.shift_pressed and focused is RSRoomTile:
				on_room_pressed(focused.room_id,true)
			else:
				return
		KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_W, KEY_D, KEY_S, KEY_A:
			var direction: int = {KEY_UP:0,KEY_W:0,KEY_RIGHT:1,KEY_D:1,KEY_DOWN:2,KEY_S:2,KEY_LEFT:3,KEY_A:3}[key]
			var destination := RSModel.neighbor(state["player"],direction)
			var found := false
			for action in RSModel.actions(levels[level_index],state):
				if action["kind"]=="walk" and action["to"]==destination:
					perform(action)
					found = true
					break
			if not found:
				feedback("这个方向暂时走不通。看看两边的门口是否对齐。")
		_:
			return
	get_viewport().set_input_as_handled()

func _new_modal(rect: Rect2) -> Panel:
	close_modal()
	modal_return_focus = get_viewport().gui_get_focus_owner()
	_set_game_focus(false)
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.z_index = 20
	add_child(modal)
	var shade := ColorRect.new()
	shade.color = Color(0.15,0.20,0.14,0.34)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var style := RSPalette.box(Color("f9f7ef"),22,Color("bdc4b2"))
	style.shadow_color = Color(0.16,0.21,0.13,0.20)
	style.shadow_size = 24
	style.shadow_offset = Vector2(0,12)
	panel.add_theme_stylebox_override("panel",style)
	modal.add_child(panel)
	return panel

func close_modal() -> void:
	if modal != null:
		modal.visible = false
		modal.queue_free()
		modal = null
		_set_game_focus(true)
		delete_armed = false
		if is_instance_valid(modal_return_focus):
			modal_return_focus.grab_focus()

func _set_game_focus(enabled: bool) -> void:
	for node in ui_root.find_children("*", "Button", true, false):
		node.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

func show_win() -> void:
	var panel := _new_modal(Rect2(382,219,676,522))
	var all_done := completed.size()==levels.size()
	_label("A LITTLE JOURNEY, COMPLETE.",Rect2(56,46,564,24),13,RSPalette.GREEN,panel)
	_label("房间相遇了。" if not all_done else "把远方，折成了家。",Rect2(52,99,572,69),38,RSPalette.INK,panel,true)
	_label("你为这座小屋，找到了一条新的路。" if not all_done else "八张小小的地图，收好了你的每一种想法。",Rect2(56,179,564,35),18,RSPalette.MUTED,panel)
	_label("%02d" % steps,Rect2(56,239,150,70),50,RSPalette.GREEN,panel,true)
	_label("你的步数",Rect2(56,312,150,28),15,RSPalette.MUTED,panel)
	_label("%02d" % levels[level_index]["optimal"],Rect2(258,239,150,70),50,RSPalette.INK,panel,true)
	_label("最短解法",Rect2(258,312,150,28),15,RSPalette.MUTED,panel)
	_label("%02d / 08" % completed.size(),Rect2(453,254,180,48),28,RSPalette.INK,panel,true)
	_label("已完成关卡",Rect2(453,312,170,28),15,RSPalette.MUTED,panel)
	var next_index := mini(level_index+1,levels.size()-1)
	if level_index == levels.size()-1:
		next_button = _button("翻开关卡手册  →",Rect2(56,393,564,57),open_levels,panel,true)
	else:
		next_button = _button("下一间  ·  %s  →" % levels[next_index]["title"],Rect2(56,393,564,57),func(): load_level(next_index),panel,true)
	_button("再试一次",Rect2(56,460,140,40),restart,panel)
	_button("撤销最后一步",Rect2(216,460,180,40),undo,panel)
	next_button.grab_focus()

func open_levels() -> void:
	var panel := _new_modal(Rect2(302,125,836,714))
	_label("THE LITTLE HOUSE / 关卡手册",Rect2(42,31,600,30),13,RSPalette.GREEN,panel)
	_label("每一间，都是一种新想法。",Rect2(38,78,745,55),32,RSPalette.INK,panel,true)
	_label("可以直接挑选任何一关。完成记录会自动保存在这台电脑。",Rect2(42,148,748,30),15,RSPalette.MUTED,panel)
	stage_buttons.clear()
	for index in levels.size():
		var col := index%2
		var row := index/2
		var mark := "✓" if index in completed else "%02d" % (index+1)
		var caption := "%s   %s" % [mark,levels[index]["title"]]
		var button := _button(caption,Rect2(42+col*386,212+row*99,366,78),func(): load_level(index),panel,index==level_index)
		button.tooltip_text = "%s · 最短 %d 步%s" % [levels[index]["tag"],levels[index]["optimal"]," · 个人最好 %d 步" % int(best[str(index)]) if best.has(str(index)) else ""]
		stage_buttons.append(button)
	var close := _button("回到小屋",Rect2(42,634,752,48),close_modal,panel)
	close.grab_focus()

func _arm_delete() -> void:
	if not delete_armed:
		delete_armed = true
		if is_instance_valid(delete_button):
			delete_button.text = "再点一次，确认删除"
		feedback("再点一次就会删除存档：进度、最好成绩与剧情记录都会清空。",10)
		return
	delete_armed = false
	var dir := DirAccess.open("user://")
	if dir:
		dir.remove(SAVE_PATH.get_file())
	completed = []
	best = {}
	level_index = 0
	intro_seen = false
	close_modal()
	load_level(0)
	_play_tone(300,0.14,0.06)
	feedback("存档已删除，从头再来。")
	_show_intro()

func open_help() -> void:
	var panel := _new_modal(Rect2(352,156,736,648))
	_label("HOW TO PLAY / 小屋使用说明",Rect2(44,34,648,30),13,RSPalette.GREEN,panel)
	_label("移动房间，也移动你的想法。",Rect2(40,87,660,57),32,RSPalette.INK,panel,true)
	_label("你是穿橘色外套的小旅人。目标是走进带箭头圆环的出口房间。",Rect2(44,166,648,58),17,RSPalette.INK,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("01  行走",Rect2(44,246,160,34),20,RSPalette.GREEN,panel)
	_label("点击带脚印的相邻房间就能走过去，前提是两边的门口对齐。",Rect2(218,241,462,60),17,RSPalette.INK,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("02  搬房",Rect2(44,325,160,34),20,RSPalette.GREEN,panel)
	_label("点击箭头，或把房间拖向空位。既能走又能搬时，点击房间会行走。",Rect2(218,320,462,60),17,RSPalette.INK,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("03  落脚",Rect2(44,404,160,34),20,RSPalette.GREEN,panel)
	_label("有人站着的房间不能搬。花朵是印章：走进去收集，再去出口。",Rect2(218,399,462,60),17,RSPalette.INK,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("方向键 / WASD 行走   ·   Z 撤销   ·   R 重置   ·   H 提示\nTab 选择房间，Enter 执行；Shift+Enter 搬房   ·   Esc 关闭",Rect2(44,487,648,60),15,RSPalette.MUTED,panel)
	var close := _button("知道了，回到小屋  →",Rect2(44,567,460,51),close_modal,panel,true)
	close.grab_focus()
	delete_button = _button("删除存档",Rect2(516,567,176,51),_arm_delete,panel)
	delete_button.tooltip_text = "清空进度、最好成绩与看过剧情的记录，并重新播放开场剧情。"

func toggle_sound() -> void:
	sound_on = not sound_on
	_save()
	_refresh(false)
	if sound_on:
		_play_tone(620,0.12,0.07)

func toggle_motion() -> void:
	motion_on = not motion_on
	_save()
	_refresh(false)

func _play_tone(frequency: float, duration: float, volume: float) -> void:
	if not sound_on:
		return
	var rate := 22050
	var count := int(rate*duration)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	for i in count:
		var t := float(i)/rate
		var attack := minf(1,t*170)
		var envelope := attack*exp(-t*12)*(1.0-float(i)/count)
		var sample := (sin(TAU*frequency*t)+0.15*sin(TAU*frequency*2*t))*envelope*volume
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	sfx.stream = wav
	sfx.play()

func _load_save() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level_index = clampi(int(cfg.get_value("progress","level",0)),0,levels.size()-1)
		completed = cfg.get_value("progress","completed",[])
		best = cfg.get_value("progress","best",{})
		sound_on = cfg.get_value("settings","sound",true)
		motion_on = cfg.get_value("settings","motion",true)
		intro_seen = bool(cfg.get_value("settings","intro_seen",false))

func _save() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress","level",level_index)
	cfg.set_value("progress","completed",completed)
	cfg.set_value("progress","best",best)
	cfg.set_value("settings","sound",sound_on)
	cfg.set_value("settings","motion",motion_on)
	cfg.set_value("settings","intro_seen",intro_seen)
	cfg.save(SAVE_PATH)
