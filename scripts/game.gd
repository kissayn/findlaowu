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
var solver: Variant = null   # RSModel.Solver（3x3 精确）或 RSModel.GreedySolver（4x4 引导式）
var hint_action: Dictionary = {}
var hinted_room := -1
var cat_mode := false   # 指挥模式：点击可达房间让老吴跑过去
var _last_hint_percent := -1
var feedback_left := 0.0
var modal: Control
var modal_return_focus: Control
var stage_buttons: Array[Button] = []
var sfx: AudioStreamPlayer
var music: AudioStreamPlayer
var music_thread: Thread
var is_won := false
var ui_root: Control
var help_button: Button
var save_enabled := true
var intro_seen := false
var tutorial_seen := false
var outro_seen: Dictionary = {}
var tutorial_active := false
var tutorial_mode := false
var tutorial_step := 0
var tutorial_overlay: Control
var tutorial_panel: Panel
var tutorial_banner: Panel
var tutorial_spot := Rect2()
var intro: RSIntro
var outro: RSOutro
var _state_revision := 0
var _tone_cache: Dictionary = {}

## 新手引导用的示例关卡：开局只有一种搬法（右下房间搬进空位），
## 搬通后正好走到出口，两步通关，便于聚光灯逐步演示。
## 它不进入 levels 数组，不影响八个正式关卡的进度与最短步数。
const DEMO_LEVEL := {
	"title": "示例小屋", "id": "demo", "act": 1, "chapter": "新手引导", "tag": "示例",
	"intro": "在这里，\n学会搬动房间。",
	"note": "跟着高亮，一步步来。这一关学会的，后面每一关都用得上。",
	"ports": [4, 10, 5, 12, 3, 6, 9, 9],
	"cells": [1, 2, 3, 4, 5, 0, 6, 7, -1],
	"player": 5, "goal": 7, "stamps": [], "optimal": 2,
}

## 引导脚本：spot 为聚光灯讲解弹窗（cell 指出高亮哪格，空表示居中弹窗），
## wait 为动手环节（等玩家真的做一次 expect 动作）。
const TUTORIAL := [
	{"kind":"spot","cell":"goal","title":"这是出口","body":"带圆环箭头的房间是出口。\n把橘色小旅人送进这间房，就通关了。","button":"下一步  →"},
	{"kind":"spot","cell":"slide","title":"房间可以搬","body":"高亮的房间挨着空位，可以搬进去。\n点击它的箭头，或把房间直接拖过去。","button":"试试看  →"},
	{"kind":"wait","expect":"slide","cell":"slide","text":"把高亮的房间搬进空位。"},
	{"kind":"spot","cell":"player","title":"你的落脚点","body":"小旅人站在有脚印的房间。\n脚下的房间搬不动，想搬它得先换个落脚点。","button":"下一步  →"},
	{"kind":"spot","cell":"","title":"以后的路","body":"看到带小标记的房间，先走进去捡起\n老吴留下的东西，再去出口。\nZ 撤销 · R 重新整理 · H 提示 · Esc 看说明。","button":"出发！  →"},
	{"kind":"wait","expect":"walk","cell":"goal","text":"走进高亮的出口房间。"},
]

func _ready() -> void:
	_setup_fonts()
	_load_save()
	sfx = AudioStreamPlayer.new()
	sfx.volume_db = 12.0
	add_child(sfx)
	music = AudioStreamPlayer.new()
	music.volume_db = -18.0
	add_child(music)
	_start_music()
	_build_ui()
	load_level(level_index)
	if save_enabled and not intro_seen:
		_show_intro()
	elif save_enabled and not tutorial_seen:
		_start_tutorial_delayed(0.6)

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
	if save_enabled and not tutorial_seen:
		_start_tutorial_delayed(1.2)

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
	theme.set_stylebox("panel", "TooltipPanel", RSPalette.box(Color("f4fafe"),8,RSPalette.LINE))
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
	button.add_theme_color_override("font_color", Color("f7fbfe") if primary else RSPalette.INK)
	button.add_theme_color_override("font_hover_color", Color("f7fbfe") if primary else RSPalette.INK)
	button.add_theme_color_override("font_pressed_color", Color("f7fbfe") if primary else RSPalette.INK)
	button.add_theme_color_override("font_focus_color", Color("f7fbfe") if primary else RSPalette.INK)
	button.add_theme_color_override("font_disabled_color", Color("94a9b8"))
	button.add_theme_stylebox_override("normal",RSPalette.box(RSPalette.GREEN if primary else Color("f0f7fb"),9,RSPalette.GREEN if primary else RSPalette.LINE))
	button.add_theme_stylebox_override("hover",RSPalette.box(Color("4a86ac") if primary else Color("e2f0f7"),9,Color("8dbdd6")))
	button.add_theme_stylebox_override("pressed",RSPalette.box(Color("2d6487") if primary else Color("d0e6f1"),9,RSPalette.GREEN))
	button.add_theme_stylebox_override("disabled",RSPalette.box(Color("e1eaf0"),9,Color("cddbe4")))
	button.add_theme_stylebox_override("focus",RSPalette.box(Color.TRANSPARENT,9,RSPalette.CLAY,3))
	button.pressed.connect(callback)
	(parent if parent != null else ui_root).add_child(button)
	return button

func _build_ui() -> void:
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)
	_label("寻找老吴",Rect2(112,47,260,59),40,RSPalette.INK,null,true)
	_label("FIND LAOWU  /  井底的寻猫之旅",Rect2(114,104,420,26),13,RSPalette.MUTED)
	_button("老吴日记  ↗",Rect2(981,66,140,48),open_levels)
	help_button = _button("玩法  ?",Rect2(1133,66,112,48),open_help)
	sound_button = _button("声音  开",Rect2(1257,66,119,48),toggle_sound)
	sound_button.tooltip_text = "切换背景音乐与操作音效（M）"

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
	hint_button = _button("给我一点提示",Rect2(64,791,285,48),on_hint_pressed)
	hint_button.tooltip_text = "根据当前局面寻找下一步（H）；求解中再次点击可取消"

	board = RSBoard.new()
	board.position = Vector2(422,222)
	board.size = Vector2(632,632)
	board.font = font
	board.room_pressed.connect(on_room_pressed)
	board.room_dragged.connect(func(room_id: int): on_room_pressed(room_id,true))
	ui_root.add_child(board)

	_label("这一关的脚印",Rect2(1110,203,265,28),14,RSPalette.GREEN)
	lbl_steps = _label("0",Rect2(1106,245,180,91),66,RSPalette.INK,null,true)
	_label("步",Rect2(1264,286,60,28),16,RSPalette.MUTED)
	lbl_breakdown = _label("行走 0  /  搬房 0",Rect2(1110,350,265,28),15,RSPalette.MUTED)
	_label("老吴的踪迹",Rect2(1110,432,265,28),14,RSPalette.GREEN)
	lbl_stamps = _label("",Rect2(1110,476,265,64),18,RSPalette.INK)
	motion_button = _button("动画  开",Rect2(1110,847,125,44),toggle_motion)
	motion_button.tooltip_text = "减少动态效果"

	lbl_feedback = _label("",Rect2(422,915,635,28),15,RSPalette.GREEN)
	_label("FINDING LAOWU, ONE ROOM AT A TIME.",Rect2(1100,917,300,24),11,RSPalette.MUTED)

func _draw() -> void:
	draw_rect(Rect2(0,0,1440,960),RSPalette.PAPER)
	# Quiet graph paper gives the whole screen a tangible architectural scale.
	for x in range(16,1440,24):
		for y in range(16,960,24):
			draw_circle(Vector2(x,y),0.65,Color(0.34,0.50,0.62,0.09))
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
			draw_string(font,Vector2(450+i*196+85,213),["A","B","C"][i],HORIZONTAL_ALIGNMENT_CENTER,20,11,RSPalette.MUTED)
			draw_string(font,Vector2(401,250+i*196+98),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,18,11,RSPalette.MUTED)

## 引导模式下返回示例关卡，其余时候返回当前正式关卡。
func active_level() -> Dictionary:
	return DEMO_LEVEL if tutorial_mode else levels[level_index]

func load_level(index: int) -> void:
	_state_revision += 1
	close_modal()
	if tutorial_active:
		_cancel_tutorial(true)
	level_index = clampi(index,0,levels.size()-1)
	state = RSModel.initial(levels[level_index])
	history.clear()
	steps = 0
	walks = 0
	slides = 0
	is_won = false
	_clear_hint()
	cat_mode = false
	_refresh(false,true)
	_save()

func _refresh(animate: bool = false, reset_avatar: bool = false) -> void:
	var level: Dictionary = active_level()
	if tutorial_mode:
		lbl_index.text = "新手引导    ·    示例小屋"
	else:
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
	board.cat_mode = cat_mode and level.has("cat")
	board.cat_reach = RSModel.cat_reachable(level,state) if level.has("cat") else {}
	board.configure(level,state,animate,reset_avatar)
	var stamp_count: int = level["stamps"].size()
	if stamp_count == 0:
		lbl_stamps.text = "这一关，直接往深处走。"
	else:
		var labels: Array = []
		var stamp_items: Array = RSModel.stamp_items(level)
		for i in stamp_count:
			var what: String = RSRoomTile.ITEM_NAMES.get(stamp_items[i],"爪印") if stamp_items[i] != "" else RSRoomTile.NAMES[level["stamps"][i]]
			labels.append(("✓  " if int(state["stamps"]) & (1<<i) else "○  ") + what + " · " + RSRoomTile.NAMES[level["stamps"][i]])
		if level.get("gates", []).is_empty():
			lbl_stamps.text = "   ".join(labels)+"\n标记的房间里留着老吴的东西，想捡就捡——不捡也能通关。"
		else:
			lbl_stamps.text = "   ".join(labels)+"\n带锁的门需要对应遗物才能通过，缺的那件得先去取。"
	if hinted_room < 0 and feedback_left <= 0:
		lbl_feedback.text = "点击房间：能走就走，能搬就搬。两者都能时，点箭头或拖动来搬房。"
	_update_hint_progress(true)
	hint_button.disabled = is_won
	queue_redraw()

func on_room_pressed(room_id: int, slide_only: bool = false) -> void:
	if modal != null or is_won:
		return
	# ---- 人猫协作：指挥老吴 ----
	var level: Dictionary = active_level()
	if level.has("cat") and not slide_only:
		if room_id == int(state["cat"]):
			cat_mode = not cat_mode
			feedback("指挥模式%s：点击橙色描边的房间让老吴跑过去；再点一次老吴取消。" % ("开启" if cat_mode else "关闭"),7)
			_refresh(false)
			_play_tone(520,0.09,0.05)
			return
		if cat_mode:
			var cat_action: Dictionary = {"kind":"cat_move","to":room_id}
			if cat_action in RSModel.actions(level,state):
				perform(cat_action)
				return
			feedback("老吴跑不到那里……搬房间给它修条路，或让它钻矮洞。",6)
			_play_tone(220,0.07,0.045)
			return
	var index: int = state["cells"].find(room_id)
	var available := RSModel.actions(active_level(),state)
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
	elif _passage_feedback(index):
		pass
	else:
		feedback("这里暂时不能走也不能搬。看看门口是否对齐，或房间是否挨着空位。")
	_play_tone(220,0.07,0.045)

## 点击了与旅人相邻、管口也对齐、却被机关挡住的房间时，给出有针对性的提示。
func _passage_feedback(index: int) -> bool:
	var level: Dictionary = active_level()
	var width := RSModel.width_of(level)
	var cells: Array = state["cells"]
	var stamps: int = int(state["stamps"])
	for d in 4:
		var dest := RSModel.neighbor(index, d, width)
		if dest < 0 or cells[dest] < 0 or dest != state["player"]:
			continue
		if not (int(level["ports"][cells[index]]) & RSModel.BITS[d] and int(level["ports"][cells[dest]]) & RSModel.OPPOSITE[d]):
			continue
		if RSModel.passage_blocked(level, cells[index], d, cells[dest], stamps):
			var back: int = RSModel.OPPOSITE_DIR[d]
			var need := RSModel.gate_need(level, cells[index], d)
			if need == "":
				need = RSModel.gate_need(level, cells[dest], back)
			if need != "":
				feedback("这道缝被东西堵住了——也许和老吴留下的%s有关。" % RSRoomTile.ITEM_NAMES.get(need,"遗物"))
			else:
				feedback("这条管道只进不出，换个方向试试。")
			return true
	return false

func perform(action: Dictionary) -> void:
	if is_won or modal != null:
		return
	# Validate the action at the boundary, including hints and keyboard input.
	if not action in RSModel.actions(active_level(),state):
		return
	_state_revision += 1
	history.append({"state":state.duplicate(true),"steps":steps,"walks":walks,"slides":slides})
	var old_stamps: int = state["stamps"]
	var old_latched: int = int(state.get("plates_latched",0))
	state = RSModel.apply_action(active_level(),state,action)
	steps += 1
	if action["kind"] == "walk":
		walks += 1
	else:
		slides += 1
	# 新手引导的动手环节：玩家做出对应动作后，稍候进入下一步。
	if tutorial_active and tutorial_step < TUTORIAL.size():
		var expect: String = TUTORIAL[tutorial_step].get("expect","")
		if expect != "" and action["kind"] == expect:
			_tutorial_queue_advance(tutorial_step)
	_clear_hint()
	if action["kind"] == "cat_move":
		if int(state.get("plates_latched",0)) & ~old_latched != 0:
			feedback("咔哒——老吴踩下了压板，闸门开了。",8)
		else:
			feedback("老吴跑过去了。",5)
		_refresh(false)
		_play_tone(430,0.08,0.05)
		return
	if not tutorial_mode and level_index == 0 and action["kind"] == "slide" and action["to"] == 7 and state["cells"][7] == levels[0]["goal"]:
		feedback("路接好了。现在点击脚印，走进出口。")
	elif int(state["stamps"]) != old_stamps:
		var picked: String = ""
		if action["kind"] == "walk":
			var sidx: int = active_level().get("stamps",[]).find(state["cells"][action["to"]])
			if sidx >= 0:
				var sitems: Array = RSModel.stamp_items(active_level())
				picked = sitems[sidx] if sidx < sitems.size() else ""
		if picked != "":
			feedback("捡到了老吴的%s！" % RSRoomTile.ITEM_NAMES.get(picked,"东西"))
		else:
			feedback("又发现一处老吴留下的痕迹。")
		_play_tone(784,0.19,0.09)
	elif state["cells"][state["player"]] == active_level()["goal"] and not RSModel.won(active_level(),state):
		feedback("到深处了，但还没捡齐老吴留下的东西。可以继续走出去。")
	else:
		feedback_left = 0
		_play_tone(360 if action["kind"]=="slide" else 560,0.09,0.055)
	_refresh(true)
	if RSModel.won(active_level(),state):
		is_won = true
		_play_tone(880,0.5,0.075)
		if not tutorial_mode:
			var level_id: String = active_level()["id"]
			if not level_id in completed:
				completed.append(level_id)
			var previous: int = int(best.get(level_id,9999))
			best[level_id] = mini(previous,steps)
			_save()
		_show_win_after_arrival(_state_revision)

func _show_win_after_arrival(revision: int) -> void:
	if board.avatar.walking:
		await board.avatar.settled
	if revision == _state_revision and is_won and modal == null and outro == null:
		var pages: Array = active_level().get("outro",[])
		if pages.is_empty() or (not tutorial_mode and int(outro_seen.get(active_level()["id"],0)) == 1):
			show_win()
		else:
			_show_outro(pages)

## 通关后先播本关结尾剧情，再弹结算面板。
func _show_outro(pages: Array) -> void:
	if not tutorial_mode:
		outro_seen[active_level()["id"]] = 1
		_save()
	outro = RSOutro.new()
	outro.font = font
	outro.pages = pages
	outro.level_title = "%s · %s" % [active_level()["chapter"],active_level()["title"]]
	outro.z_index = 100
	add_child(outro)
	outro.finished.connect(_on_outro_finished)

func _on_outro_finished() -> void:
	if outro == null:
		return
	outro.queue_free()
	outro = null
	if is_won:
		show_win()

## 通关全部关卡后的团圆结局页：收束叙事、陈列一路捡到的遗物与全程步数。
func _show_ending() -> void:
	var panel := _new_modal(Rect2(342,90,776,700))
	_label("REUNION / 结局",Rect2(52,36,600,26),13,RSPalette.GREEN,panel)
	_label("找到你了，老吴。",Rect2(48,76,680,80),44,RSPalette.INK,panel,true)
	_label("铃铛没了，爪子全是泥。它扑进怀里的力气，一点也没少。\n从井口到泵房最深处，每一步都算数。",Rect2(52,166,672,64),18,RSPalette.MUTED,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var shelf := PackedStringArray()
	for l in levels:
		for item in RSModel.stamp_items(l):
			var item_name: String = RSRoomTile.ITEM_NAMES.get(item,item)
			if not shelf.has(item_name):
				shelf.append(item_name)
	_label("老吴一路上留下的（可在日记本重玩收集）：  " + " · ".join(shelf),Rect2(52,250,672,30),15,RSPalette.INK,panel)
	var total := 0
	for l in levels:
		if best.has(l["id"]):
			total += int(best[l["id"]])
	_label("%04d" % total,Rect2(52,306,220,70),46,RSPalette.GREEN,panel,true)
	_label("全程步数\n（每关个人最好成绩之和）",Rect2(52,380,220,54),14,RSPalette.MUTED,panel)
	_label("本关 %02d 步" % steps,Rect2(300,318,220,40),28,RSPalette.INK,panel,true)
	_label("全部 %02d 关都通关了。所有关卡都能重玩，\n也可以在日记本里逐关回顾这段日记。",Rect2(300,374,430,54),15,RSPalette.MUTED,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_button = _button("再走一遍  ·  从井口开始",Rect2(52,470,340,52),func(): load_level(0),panel,true)
	_button("翻开老吴日记",Rect2(412,470,312,52),open_levels,panel)
	next_button.grab_focus()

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
	if tutorial_active:
		_show_tutorial_step()

func restart() -> void:
	if tutorial_mode:
		load_tutorial_level()
		feedback("示例小屋回到最初的样子了。")
		if tutorial_active:
			_show_tutorial_step()
		return
	load_level(level_index)
	feedback("房间回到最初的样子了。")

func _clear_hint() -> void:
	solver = null
	hint_action = {}
	hinted_room = -1
	_last_hint_percent = -1

func _update_hint_progress(force: bool = false) -> void:
	if solver == null:
		if hint_button.text != "给我一点提示":
			hint_button.text = "给我一点提示"
		_last_hint_percent = -1
		return
	var explored: int = solver.parents.size()
	var percent: int = int(float(explored) / float(maxi(1,solver.limit)) * 100.0)
	if force or percent != _last_hint_percent:
		hint_button.text = "正在想一想… %d%%" % percent
		_last_hint_percent = percent

func on_hint_pressed() -> void:
	if is_won:
		return
	if solver != null:
		cancel_hint()
	else:
		request_hint()

func request_hint() -> void:
	if solver != null or is_won:
		return
	# 协作关：双角色状态空间对提示搜索太大，降级为口头建议。
	if active_level().has("cat"):
		feedback("这一关要一人一猫配合。分别想想两条路：主人要走哪儿，老吴先替你踩哪块压板。",10)
		return
	# 3x3 用精确广度优先；4x4 状态空间太大，改用启发式引导搜索。
	if RSModel.width_of(active_level()) > 3:
		solver = RSModel.GreedySolver.new()
	else:
		solver = RSModel.Solver.new()
	solver.begin(active_level(),state)
	feedback("让我看看现在的房间，找一条通往出口的路；再次点击按钮或按 H 可取消。",30)
	_refresh(false)

func cancel_hint() -> void:
	if solver == null:
		return
	_clear_hint()
	feedback("不找了。你可以自己再试试。",5)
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
		_update_hint_progress(false)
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
	if intro != null or outro != null:
		return
	# 聚光灯讲解弹窗期间不响应游戏按键，只允许点击弹窗按钮。
	if tutorial_active and TUTORIAL[tutorial_step]["kind"] == "spot":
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
			on_hint_pressed()
		KEY_M:
			toggle_sound()
		KEY_G:
			# 指挥老吴：协作关里按 G 等于点击老吴所在的房间。
			if active_level().has("cat") and modal == null and not is_won:
				on_room_pressed(int(state["cat"]))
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
			for action in RSModel.actions(active_level(),state):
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
	shade.color = Color(0.12,0.20,0.28,0.34)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var style := RSPalette.box(Color("eef6fb"),22,Color("b5cad9"))
	style.shadow_color = Color(0.12,0.20,0.28,0.20)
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
	if tutorial_mode:
		var panel := _new_modal(Rect2(462,320,516,320))
		_label("TUTORIAL COMPLETE / 引导完成",Rect2(44,34,428,26),13,RSPalette.GREEN,panel)
		_label("学会搬房间了。",Rect2(40,78,436,60),32,RSPalette.INK,panel,true)
		_label("真正的旅程从下一间小屋开始。\n每一步都可以撤销，放心去试。",Rect2(44,156,428,80),17,RSPalette.MUTED,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_button = _button("进入第一关  →",Rect2(44,248,428,48),_exit_tutorial_to_first,panel,true)
		_button("再练一次",Rect2(44,304,428,40),restart,panel)
		next_button.grab_focus()
		return
	# 全部通关时，结算弹窗让位给团圆结局页（重玩终章也一样）。
	# 团圆结局页只在通关终章时播放；重玩前面的关卡不剧透，走普通结算→日记本。
	if completed.size()==levels.size() and active_level()["id"]=="finale":
		_show_ending()
		return
	var panel := _new_modal(Rect2(382,219,676,522))
	var level: Dictionary = levels[level_index]
	_label("寻找老吴 · 又近了一步",Rect2(56,40,564,24),13,RSPalette.GREEN,panel)
	_label(level.get("win_title","找到出口了。"),Rect2(52,86,572,56),34,RSPalette.INK,panel,true)
	# 大星星居中。
	var star_count: int = _stars_for(level,steps)
	var star_text := "★★★" if star_count >= 3 else ("★★☆" if star_count == 2 else "★☆☆")
	var star_label := _label(star_text,Rect2(56,166,564,104),56,RSPalette.GOLD,panel,true)
	star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var steps_label := _label("本关 %d 步 · %s %d 步" % [steps,"最短解法" if level.has("optimal") else "参考",int(level.get("optimal",level.get("ref",0)))],Rect2(56,276,564,30),16,RSPalette.MUTED,panel)
	steps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 老吴日记：完成这一关，写下新的一篇。
	var card := Panel.new()
	card.position = Vector2(56,322)
	card.size = Vector2(564,96)
	card.add_theme_stylebox_override("panel",RSPalette.box(Color("fbf0bd"),10,RSPalette.LINE,1))
	panel.add_child(card)
	_label("老吴日记 · 今天",Rect2(18,10,300,22),12,RSPalette.CLAY,card)
	_label(String(level.get("diary","")),Rect2(18,34,528,56),13,RSPalette.INK,card).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_button = _button("翻开老吴日记  →",Rect2(56,438,564,57),open_levels,panel,true)
	next_button.grab_focus()

## ---- 老吴日记：完成的关卡变成便签纸贴在日记本里 ----

## 星级：达到参考步数 3 星，1.4 倍以内 2 星，其余 1 星。
func _stars_for(level: Dictionary, steps_used: int) -> int:
	var target: int = int(level.get("optimal",level.get("ref",steps_used)))
	if steps_used <= target:
		return 3
	return 2 if steps_used <= int(ceil(target*1.4)) else 1

func _note_label(parent: Control, rect: Rect2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.position = rect.position
	l.size = rect.size
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func open_levels() -> void:
	# 全屏日记本：左右两页书页，左页第一幕、右页第二幕，便签贴在页面上。
	var panel := _new_modal(Rect2(0,0,1440,960))
	_label("THE LITTLE HOUSE / 老吴日记",Rect2(60,30,600,26),13,RSPalette.GREEN,panel)
	_label("日记本",Rect2(56,58,500,54),34,RSPalette.INK,panel,true)
	_label("完成的关卡会写成便签贴在这里。点空白的便签，就是还没走到的路。",Rect2(60,120,760,26),14,RSPalette.MUTED,panel)
	_button("重看新手引导",Rect2(1010,50,200,48),_replay_tutorial,panel)
	var close := _button("合上日记",Rect2(1230,50,160,48),close_modal,panel)
	close.grab_focus()
	# 三页书页背景 + 中缝：第一幕 / 第二幕 / 第三幕·一人一猫。
	for page in 3:
		var pg := Panel.new()
		pg.position = Vector2(40+page*460,168)
		pg.size = Vector2(440,724)
		pg.add_theme_stylebox_override("panel",RSPalette.box(Color("f6efe2"),10,Color("e2d7c3"),1))
		panel.add_child(pg)
	for spine_x in [488,948]:
		var spine := ColorRect.new()
		spine.color = Color("e2d7c3")
		spine.position = Vector2(spine_x,168)
		spine.size = Vector2(4,724)
		panel.add_child(spine)
	_label("第一幕 · 井下水道",Rect2(55,184,400,28),15,RSPalette.GREEN,panel)
	_label("第二幕 · 泵房之下",Rect2(515,184,400,28),15,RSPalette.GREEN,panel)
	_label("第三幕 · 一人一猫",Rect2(975,184,400,28),15,RSPalette.GREEN,panel)
	stage_buttons.clear()
	var slot_of_act := {1:0,2:0,3:0}
	for index in levels.size():
		var level: Dictionary = levels[index]
		var level_id: String = level["id"]
		var done: bool = level_id in completed
		var is_current: bool = index == level_index and not tutorial_mode
		var act: int = int(level.get("act",1))
		# 每页 6 张便签（2 列 × 3 行）；序号按幕内计数，三页互不干扰。
		var slot: int = slot_of_act[act]
		slot_of_act[act] = slot + 1
		var col: int = slot % 2
		var row: int = slot / 2
		var note := _button("",Rect2(55+(act-1)*460+col*215,230+row*218,195,198),func(): load_level(index),panel,false)
		# 便签纸样式：完成的关贴上写满字的便签，没完成的贴空白便签。
		var sticky := Color("fbe2ba") if act == 2 else Color("fbf0bd")
		if done:
			note.add_theme_stylebox_override("normal",RSPalette.box(sticky,10,RSPalette.CLAY if is_current else RSPalette.LINE,2 if is_current else 1))
			note.add_theme_stylebox_override("hover",RSPalette.box(sticky.lightened(0.05),10,RSPalette.CLAY,1.5))
			note.add_theme_stylebox_override("pressed",RSPalette.box(sticky.darkened(0.05),10,RSPalette.CLAY,1.5))
		else:
			var blank := Color("efe9dd")
			note.add_theme_stylebox_override("normal",RSPalette.box(blank,10,RSPalette.CLAY if is_current else Color("d9d1c1"),2 if is_current else 1))
			note.add_theme_stylebox_override("hover",RSPalette.box(Color("f5efe3"),10,RSPalette.CLAY,1.5))
			note.add_theme_stylebox_override("pressed",RSPalette.box(Color("e7e0d2"),10,RSPalette.CLAY,1.5))
		note.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		note.rotation_degrees = -1.2 if index % 2 == 0 else 1.2
		note.pivot_offset = Vector2(97.5,99.0)
		var best_steps: Variant = best.get(level_id)
		if done:
			var stars: int = _stars_for(level,int(best_steps))
			var star_text := "★★★" if stars >= 3 else ("★★☆" if stars == 2 else "★☆☆")
			_note_label(note,Rect2(12,8,108,28),"%02d · %s"%[index+1,level["title"]],12,RSPalette.INK)
			_note_label(note,Rect2(118,6,64,30),star_text,16,RSPalette.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
			_note_label(note,Rect2(12,38,172,150),String(level.get("diary","")),11,RSPalette.MUTED)
			var tip: String = String(level.get("diary",""))
			if best_steps != null:
				tip += "\n个人最好 %d 步（参考 %d 步）" % [int(best_steps),int(level.get("optimal",level.get("ref",0)))]
			note.tooltip_text = tip
		else:
			_note_label(note,Rect2(12,8,176,28),"%02d · %s"%[index+1,level["title"]],12,Color("9a917e"))
			_note_label(note,Rect2(12,38,172,80),"（空白的一页）\n还没写到这里。点进去，把这一页补上。",11,Color("b0a692"))
		stage_buttons.append(note)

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
	tutorial_seen = false
	outro_seen = {}
	close_modal()
	load_level(0)
	_play_tone(300,0.14,0.06)
	feedback("存档已删除，从头再来。")
	_show_intro()

## ---- 新手引导（示例关卡 + 聚光灯） ----

func _start_tutorial_delayed(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	start_tutorial()

func start_tutorial() -> void:
	if tutorial_active or intro != null:
		return
	tutorial_active = true
	tutorial_mode = true
	tutorial_step = 0
	load_tutorial_level()
	_show_tutorial_step()

## 载入示例关卡；不写入进度与最短步数。
func load_tutorial_level() -> void:
	_state_revision += 1
	close_modal()
	state = RSModel.initial(DEMO_LEVEL)
	history.clear()
	steps = 0
	walks = 0
	slides = 0
	is_won = false
	_clear_hint()
	_refresh(false,true)

func _show_tutorial_step() -> void:
	_close_tutorial_popup()
	_close_tutorial_banner()
	_ensure_tutorial_overlay()
	var step: Dictionary = TUTORIAL[tutorial_step]
	var cell_index := _tutorial_cell_index(step)
	tutorial_spot = Rect2()
	if cell_index >= 0:
		var local := board.cell_rect(cell_index)
		tutorial_spot = Rect2(board.position + local.position, local.size)
	tutorial_overlay.queue_redraw()
	if step["kind"] == "spot":
		_show_tutorial_popup(step)
	else:
		_show_tutorial_banner(step["text"])

func _ensure_tutorial_overlay() -> void:
	if tutorial_overlay != null and is_instance_valid(tutorial_overlay):
		return
	tutorial_overlay = Control.new()
	tutorial_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_overlay.z_index = 15
	tutorial_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_overlay.draw.connect(_draw_tutorial_overlay)
	add_child(tutorial_overlay)

## 聚光灯：全屏压暗，只留高亮格子常亮，并描边强调。
func _draw_tutorial_overlay() -> void:
	if tutorial_spot.size == Vector2.ZERO:
		return
	var dim := Color(0.04,0.08,0.13,0.52)
	var r := tutorial_spot
	tutorial_overlay.draw_rect(Rect2(0,0,1440,r.position.y),dim)
	tutorial_overlay.draw_rect(Rect2(0,r.position.y,r.position.x,r.size.y),dim)
	tutorial_overlay.draw_rect(Rect2(r.end.x,r.position.y,1440-r.end.x,r.size.y),dim)
	tutorial_overlay.draw_rect(Rect2(0,r.end.y,1440,960-r.end.y),dim)
	tutorial_overlay.draw_style_box(RSPalette.box(Color(1,1,1,0.05),14,RSPalette.CLAY,3),r.grow(5))
	# 弹窗与高亮区域之间的连线。
	if tutorial_panel != null and is_instance_valid(tutorial_panel):
		var from: Vector2
		if tutorial_panel.position.x + tutorial_panel.size.x*0.5 < r.position.x + r.size.x*0.5:
			from = tutorial_panel.position + Vector2(tutorial_panel.size.x,tutorial_panel.size.y*0.5)
		else:
			from = tutorial_panel.position + Vector2(0,tutorial_panel.size.y*0.5)
		var target := Vector2(clampf(from.x,r.position.x,r.end.x),clampf(from.y,r.position.y,r.end.y))
		tutorial_overlay.draw_line(from,target,RSPalette.CLAY,2.0,true)
		tutorial_overlay.draw_circle(target,5.0,RSPalette.CLAY)

func _tutorial_cell_index(step: Dictionary) -> int:
	var level := active_level()
	match step.get("cell",""):
		"goal":
			return state["cells"].find(level["goal"])
		"player":
			return int(state["player"])
		"slide":
			for action in RSModel.actions(level,state):
				if action["kind"] == "slide":
					return int(action["from"])
			return -1
		_:
			return -1

func _show_tutorial_popup(step: Dictionary) -> void:
	var centered: bool = step.get("cell","") == ""
	tutorial_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := Panel.new()
	var style := RSPalette.box(Color("eef6fb"),18,Color("b5cad9"))
	style.shadow_color = Color(0.12,0.20,0.28,0.30)
	style.shadow_size = 20
	style.shadow_offset = Vector2(0,10)
	panel.add_theme_stylebox_override("panel",style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var title_size := 20
	var body_size := 14
	if centered:
		panel.position = Vector2(462,330)
		panel.size = Vector2(516,300)
		title_size = 28
		body_size = 17
	else:
		panel.position = Vector2(96,420)
		panel.size = Vector2(330,240)
	tutorial_overlay.add_child(panel)
	tutorial_panel = panel
	var body := Label.new()
	body.text = step["body"]
	body.add_theme_font_override("font",font)
	body.add_theme_font_size_override("font_size",body_size)
	body.add_theme_color_override("font_color",RSPalette.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body)
	var title := Label.new()
	title.text = step["title"]
	title.add_theme_font_override("font",title_font)
	title.add_theme_font_size_override("font_size",title_size)
	title.add_theme_color_override("font_color",RSPalette.INK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(title)
	var next_button_rect: Rect2
	var skip_button_rect: Rect2
	if centered:
		title.position = Vector2(44,30)
		title.size = Vector2(428,46)
		body.position = Vector2(44,96)
		body.size = Vector2(428,120)
		next_button_rect = Rect2(44,232,300,46)
		skip_button_rect = Rect2(360,232,112,46)
	else:
		title.position = Vector2(24,18)
		title.size = Vector2(282,34)
		body.position = Vector2(24,60)
		body.size = Vector2(282,116)
		next_button_rect = Rect2(24,186,190,40)
		skip_button_rect = Rect2(222,186,84,40)
	var next := _button(step["button"],next_button_rect,_tutorial_advance,panel,true)
	_button("跳过  »",skip_button_rect,_skip_tutorial,panel)
	next.grab_focus()

func _show_tutorial_banner(text: String) -> void:
	tutorial_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_banner = Panel.new()
	var style := RSPalette.box(Color("f4fafe"),12,RSPalette.GREEN)
	style.shadow_color = Color(0.12,0.20,0.28,0.30)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0,8)
	tutorial_banner.add_theme_stylebox_override("panel",style)
	tutorial_banner.position = Vector2(402,860)
	tutorial_banner.size = Vector2(672,50)
	tutorial_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	tutorial_overlay.add_child(tutorial_banner)
	var label := Label.new()
	label.text = text
	label.position = Vector2(22,0)
	label.size = Vector2(528,50)
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_color_override("font_color",RSPalette.INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_banner.add_child(label)
	_button("跳过  »",Rect2(558,8,102,34),_skip_tutorial,tutorial_banner)

func _tutorial_queue_advance(expected: int) -> void:
	await get_tree().create_timer(0.9).timeout
	if tutorial_active and tutorial_step == expected and TUTORIAL[expected]["kind"] == "wait":
		_tutorial_advance()

func _tutorial_advance() -> void:
	if not tutorial_active:
		return
	tutorial_step += 1
	if tutorial_step >= TUTORIAL.size():
		_finish_tutorial()
	else:
		_show_tutorial_step()

## 走完引导：写入记录，收起聚光灯；随后（若通关）弹出完成弹窗。
func _finish_tutorial() -> void:
	if not tutorial_active:
		return
	tutorial_active = false
	tutorial_step = 0
	tutorial_seen = true
	_save()
	_close_tutorial_popup()
	_close_tutorial_banner()
	_close_tutorial_overlay()
	feedback("学会了吗？随时可以在老吴日记里重看这段引导。",8)

## 玩家主动跳过：直接进入第一关。
func _skip_tutorial() -> void:
	_cancel_tutorial(true)
	load_level(0)
	feedback("随时可以在老吴日记里重看新手引导。",8)

## 中途切换关卡等场合安静收尾；mark_seen 为 false 时还会再次出现。
func _cancel_tutorial(mark_seen: bool) -> void:
	tutorial_active = false
	tutorial_step = 0
	tutorial_mode = false
	_close_tutorial_popup()
	_close_tutorial_banner()
	_close_tutorial_overlay()
	if mark_seen:
		tutorial_seen = true
		_save()

func _close_tutorial_popup() -> void:
	if tutorial_panel != null and is_instance_valid(tutorial_panel):
		tutorial_panel.queue_free()
	tutorial_panel = null

func _close_tutorial_banner() -> void:
	if tutorial_banner != null and is_instance_valid(tutorial_banner):
		tutorial_banner.queue_free()
	tutorial_banner = null

func _close_tutorial_overlay() -> void:
	if tutorial_overlay != null and is_instance_valid(tutorial_overlay):
		tutorial_overlay.queue_free()
	tutorial_overlay = null
	tutorial_spot = Rect2()

func _exit_tutorial_to_first() -> void:
	tutorial_mode = false
	load_level(0)

func _replay_tutorial() -> void:
	close_modal()
	_cancel_tutorial(false)
	tutorial_seen = false
	start_tutorial()

func _replay_outro() -> void:
	var pages: Array = active_level().get("outro",[])
	if pages.is_empty() or tutorial_mode or outro != null:
		return
	close_modal()
	_show_outro(pages)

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
	_label("有人站着的房间不能搬。带标记的房间藏着老吴留下的东西：走进去收集。",Rect2(218,399,462,60),17,RSPalette.INK,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("方向键 / WASD 行走   ·   Z 撤销   ·   R 重置   ·   H 提示\nTab 选择房间，Enter 执行；Shift+Enter 搬房   ·   Esc 关闭",Rect2(44,487,648,60),15,RSPalette.MUTED,panel)
	var close := _button("知道了，回到小屋  →",Rect2(44,567,300,51),close_modal,panel,true)
	close.grab_focus()
	var replay_outro_button := _button("重看本关结尾",Rect2(356,567,152,51),_replay_outro,panel)
	replay_outro_button.disabled = tutorial_mode or active_level().get("outro",[]).is_empty()
	replay_outro_button.tooltip_text = "再次播放当前关卡的结尾剧情（首关无结尾剧情时不可用）"
	delete_button = _button("删除存档",Rect2(516,567,176,51),_arm_delete,panel)
	delete_button.tooltip_text = "清空进度、最好成绩、剧情与引导记录，并重新播放开场剧情。"

func toggle_sound() -> void:
	sound_on = not sound_on
	_save()
	_refresh(false)
	if music != null and music.stream != null:
		if sound_on:
			music.play()
		else:
			music.stop()
	if sound_on:
		_play_tone(620,0.12,0.07)

## 在后台线程合成 BGM（首次约几秒，之后读缓存），完成后主线程播放。
func _start_music() -> void:
	music_thread = Thread.new()
	music_thread.start(_build_music)

func _build_music() -> void:
	var stream := RSMusic.make_stream()
	_on_music_ready.call_deferred(stream)

func _on_music_ready(stream: AudioStream) -> void:
	if music == null or not is_instance_valid(music):
		return
	music.stream = stream
	if sound_on:
		music.play()
	if music_thread != null:
		music_thread.wait_to_finish()
		music_thread = null

func _exit_tree() -> void:
	if music_thread != null:
		music_thread.wait_to_finish()
		music_thread = null

func toggle_motion() -> void:
	motion_on = not motion_on
	_save()
	_refresh(false)

func _build_tone_wav(frequency: float, duration: float, volume: float) -> AudioStreamWAV:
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
	return wav

func _play_tone(frequency: float, duration: float, volume: float) -> void:
	if not sound_on:
		return
	var key := Vector3(frequency,duration,volume)
	if not _tone_cache.has(key):
		_tone_cache[key] = _build_tone_wav(frequency,duration,volume)
	sfx.stream = _tone_cache[key]
	sfx.play()

## 旧存档按关卡序号记录；关卡重排后改用稳定 id，读取时自动迁移。
const LEGACY_ORDER := ["call","gap","move","bell","far","paw2","detour","deep"]

func _level_ids() -> Array:
	var ids: Array = []
	for l in levels:
		ids.append(l["id"])
	return ids

func _legacy_to_id(key: Variant) -> String:
	var index := int(key)
	if index < 0 or index >= LEGACY_ORDER.size():
		return ""
	return LEGACY_ORDER[index]

func _normalize_completed(value: Variant, version: int) -> Array:
	var out: Array = []
	var ids := _level_ids()
	for v in value:
		var id := String(v) if version >= 2 else _legacy_to_id(v)
		if id != "" and ids.has(id) and not out.has(id):
			out.append(id)
	return out

func _normalize_best(value: Variant, version: int) -> Dictionary:
	var out := {}
	var ids := _level_ids()
	for k in value.keys():
		var id := String(k) if version >= 2 else _legacy_to_id(k)
		if id != "" and ids.has(id):
			out[id] = value[k]
	return out

func _normalize_outro(value: Variant, version: int) -> Dictionary:
	var out := {}
	for k in value.keys():
		var id := String(k) if version >= 2 else _legacy_to_id(k)
		if id != "":
			out[id] = value[k]
	return out

func _load_save() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var version := int(cfg.get_value("progress","version",1))
		completed = _normalize_completed(cfg.get_value("progress","completed",[]),version)
		best = _normalize_best(cfg.get_value("progress","best",{}),version)
		sound_on = cfg.get_value("settings","sound",true)
		motion_on = cfg.get_value("settings","motion",true)
		intro_seen = bool(cfg.get_value("settings","intro_seen",false))
		tutorial_seen = bool(cfg.get_value("settings","tutorial_v2",false))
		outro_seen = _normalize_outro(cfg.get_value("settings","outro_seen",{}),version)
		var saved: Variant = cfg.get_value("progress","level",0)
		var saved_id := String(saved) if version >= 2 else _legacy_to_id(saved)
		var found := _level_ids().find(saved_id)
		level_index = found if found >= 0 else 0

func _save() -> void:
	if not save_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress","version",2)
	cfg.set_value("progress","level",active_level()["id"])
	cfg.set_value("progress","completed",completed)
	cfg.set_value("progress","best",best)
	cfg.set_value("settings","sound",sound_on)
	cfg.set_value("settings","motion",motion_on)
	cfg.set_value("settings","intro_seen",intro_seen)
	cfg.set_value("settings","tutorial_v2",tutorial_seen)
	cfg.set_value("settings","outro_seen",outro_seen)
	cfg.save(SAVE_PATH)
