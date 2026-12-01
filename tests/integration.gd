extends SceneTree

var checks := 0
var failures := 0
var game: Control

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL UI: ",message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://Main.tscn").instantiate()
	game.save_enabled = false
	# Ending stories now play on fresh completions; mark them seen so the
	# core interaction checks below exercise the plain win modal.
	game.outro_seen = {"call":1,"move":1,"bell":1,"far":1,"detour":1,"deep":1,
		"pump1":1,"valve1":1,"gate1":1,"echo":1,"flood":1,"finale":1,
		"coop1":1,"coop2":1,"coop3":1}
	root.add_child(game)
	await process_frame
	game.motion_on = false
	game.sound_on = false
	game.load_level(0)
	game.on_room_pressed(7)
	check(game.steps==1 and game.board.tiles[7].can_walk,"Exit becomes walkable without switching modes")
	check(game.state["cells"][7]==7,"Mouse slide moves exit into correct gap")
	game.on_room_pressed(7)
	check(game.is_won and game.modal!=null,"Mouse walking opens completion modal")
	check(game.steps==2 and game.walks==1 and game.slides==1,"Action counters agree")
	game.undo()
	check(not game.is_won and game.modal==null and game.steps==1,"Undo from victory restores playable state")
	game.undo()
	check(game.state==RSModel.initial(game.levels[0]),"Full undo restores starting scene")
	game.load_level(0)
	game.on_room_pressed(6)
	check(game.board.tiles[6].can_walk and game.board.tiles[6].can_slide,"A room can expose both actions simultaneously")
	check(game.board.tiles[6].slide_button.visible,"Ambiguous room has a separate slide arrow")
	game.on_room_pressed(6)
	check(game.state["player"]==7 and game.state["cells"].find(-1)==6,"Default ambiguous click walks and keeps gap unchanged")
	game.undo()
	game.board.tiles[6].slide_button.pressed.emit()
	check(game.state["player"]==4 and game.state["cells"][6]==6,"Independent arrow slides instead of walking")
	game.undo()
	var drag_data := {"type":"roomshift_room","room_id":6}
	check(game.board.drop_zone._can_drop_data(Vector2.ZERO,drag_data),"Gap accepts a legal adjacent room")
	check(not game.board.drop_zone._can_drop_data(Vector2.ZERO,{"type":"roomshift_room","room_id":0}),"Gap rejects occupied-room drag")
	check(not game.board.drop_zone._can_drop_data(Vector2.ZERO,{"type":"roomshift_room","room_id":1}),"Gap rejects nonadjacent-room drag")
	check(not game.board.drop_zone._can_drop_data(Vector2.ZERO,"unrelated"),"Gap ignores unrelated drag data")
	game.board.drop_zone._drop_data(Vector2.ZERO,drag_data)
	check(game.steps==2 and game.state["player"]==4 and game.state["cells"][6]==6,"Dropping room performs exactly one slide")
	game.restart()
	check(game.steps==0 and game.history.is_empty(),"Restart clears action history")
	game.open_help()
	check(game.undo_button.focus_mode==Control.FOCUS_NONE,"Modal excludes background controls from keyboard focus")
	game.close_modal()
	check(game.undo_button.focus_mode==Control.FOCUS_ALL,"Closing modal restores keyboard access")
	for index in game.levels.size():
		game.load_level(index)
		if game.levels[index].has("cat"):
			continue
		var solver: Variant = RSModel.GreedySolver.new() if RSModel.width_of(game.levels[index])>3 else RSModel.Solver.new()
		solver.begin(game.levels[index],game.state)
		while not solver.done:
			solver.advance(1500)
		var sequence: Array = solver.solution.duplicate(true)
		for action in sequence:
			game.perform(action)
		check(game.is_won,"Complete level %d through real scene methods"%(index+1))
		check(game.steps==solver.solution.size(),"Scene step counter matches solver")
		game.undo()
		check(not game.is_won and game.modal==null,"Final action is reversible")
		game.restart()
		check(game.steps==0 and int(game.state["stamps"])==0,"Restart clears collected stamps")
		await process_frame
	# 协作关：回放示范解法（可解性已由 tests/coop_check.gd 单独验证）。
	var coop_demos := {
		"coop1":[{"kind":"slide","from":8,"to":7},{"kind":"cat_move","to":0},
			{"kind":"walk","from":6,"to":7},{"kind":"walk","from":7,"to":4},
			{"kind":"walk","from":4,"to":1},{"kind":"walk","from":1,"to":2}],
		"coop2":[{"kind":"slide","from":8,"to":7},{"kind":"cat_move","to":0},
			{"kind":"walk","from":6,"to":7},{"kind":"walk","from":7,"to":4},
			{"kind":"walk","from":4,"to":1},{"kind":"cat_move","to":3},
			{"kind":"walk","from":1,"to":2}],
		"coop3":[{"kind":"cat_move","to":14},{"kind":"walk","from":13,"to":9},
			{"kind":"walk","from":9,"to":5},{"kind":"cat_move","to":8},
			{"kind":"walk","from":5,"to":1},{"kind":"walk","from":1,"to":2},
			{"kind":"walk","from":2,"to":3}],
	}
	for index in game.levels.size():
		var coop_level: Dictionary = game.levels[index]
		if not coop_level.has("cat"):
			continue
		game.load_level(index)
		for action in coop_demos[coop_level["id"]]:
			check(action in RSModel.actions(coop_level,game.state),"Coop %s action is legal"%coop_level["id"])
			game.perform(action)
		check(game.is_won,"Complete coop level %s through real scene methods"%coop_level["id"])
		game.restart()
		await process_frame
	game.load_level(5)
	game.request_hint()
	var deadline := Time.get_ticks_msec()+10000
	while game.solver!=null and Time.get_ticks_msec()<deadline:
		await process_frame
	check(game.hinted_room>=0,"Incremental hint solver completes while game updates")
	check(game.hint_action in RSModel.actions(game.levels[5],game.state),"Hint selects a legal current action")
	game.perform(game.hint_action)
	check(game.hinted_room==-1 and game.hint_action.is_empty(),"Action clears stale hint")
	game.open_levels()
	check(game.stage_buttons.size()==15,"Level picker exposes every level")
	game.close_modal()
	await process_frame
	# 4x4 关 → 3x3 协作关：上一关多余的房间贴图必须清干净，
	# 否则旧出口/遗物标记会叠在新棋盘上出现两个出口。
	game.load_level(11)
	check(game.board.tiles.size()==game.levels[11]["ports"].size(),"4x4 board has one tile per room")
	game.load_level(12)
	check(game.board.tiles.size()==game.levels[12]["ports"].size(),"Switching to 3x3 coop clears stale tiles")
	var only_one_exit := true
	for room_id in game.board.tiles:
		if int(room_id) >= game.levels[12]["ports"].size() or game.board.tiles[room_id].is_goal != (int(room_id)==int(game.levels[12]["goal"])):
			only_one_exit = false
	check(only_one_exit,"Only the current exit is marked after switching levels")
	await process_frame
	# Exercise keyboard routing while a room button owns focus.
	game.load_level(0)
	game.on_room_pressed(6)
	game.board.tiles[6].grab_focus()
	var event := InputEventKey.new()
	event.keycode=KEY_ENTER
	event.pressed=true
	event.shift_pressed=true
	game._input(event)
	check(game.state["player"]==4 and game.state["cells"][6]==6,"Shift+Enter provides keyboard access to ambiguous slide")
	game.load_level(1)
	var start_pos: int = game.state["player"]
	event.keycode=KEY_DOWN
	event.shift_pressed=false
	game._input(event)
	check(game.state["player"]!=start_pos,"Directional key walks instead of only moving button focus")
	# The character walks independently from room tweens and quiet UI refreshes.
	game.motion_on = true
	game.load_level(1)
	var start_visual: Vector2 = game.board.avatar.position
	game.on_room_pressed(1)
	var destination: Vector2 = game.board.avatar.target_position
	check(game.board.avatar.walking,"Walking action starts the character gait")
	check(game.board.avatar.position.is_equal_approx(start_visual),"Character doesn't teleport on a walking action")
	await create_timer(0.15).timeout
	check(game.board.avatar.position.distance_to(start_visual)>1 and game.board.avatar.position.distance_to(destination)>1,"Character crosses the corridor during the animation")
	check(game.board.avatar.phase>0,"Walking phase advances the legs and arms")
	var before_refresh: Vector2 = game.board.avatar.position
	game._refresh(false)
	check(game.board.avatar.walking and game.board.avatar.position.is_equal_approx(before_refresh),"Updating hints or labels doesn't interrupt the gait")
	await game.board.avatar.settled
	check(not game.board.avatar.walking and game.board.avatar.phase==0,"Character returns to an idle pose on arrival")
	check(game.board.avatar.position.is_equal_approx(destination),"Character stops exactly in the destination room")
	game.load_level(1)
	game.on_room_pressed(1)
	game.on_room_pressed(0)
	check(game.board.avatar.walking and game.board.avatar._waypoints.size()==1,"Rapid clicks queue their walking routes")
	await game.board.avatar.settled
	check(game.board.avatar.position.is_equal_approx(start_visual),"Queued walk follows both rooms before returning")
	game.on_room_pressed(1)
	game.undo()
	check(not game.board.avatar.walking and game.board.avatar.position.is_equal_approx(start_visual),"Undo cancels the previous visual journey")
	game.on_room_pressed(1)
	game.motion_on = false
	game._refresh(false)
	check(not game.board.avatar.walking and game.board.avatar.position.is_equal_approx(game.board.avatar.target_position),"Reduced-motion setting stops movement immediately")
	game.motion_on = true
	game.load_level(0)
	game.on_room_pressed(7)
	game.on_room_pressed(7)
	check(game.is_won and game.modal==null and game.board.avatar.walking,"Win popup waits for the final walk")
	await game.board.avatar.settled
	check(game.modal!=null,"Win popup appears after arrival")
	game.restart()
	game.on_room_pressed(7)
	game.on_room_pressed(7)
	game.undo()
	await create_timer(0.55).timeout
	check(not game.is_won and game.modal==null,"Undo during final walk prevents a stale win popup")
	# Ending story: a fresh completion plays the outro first, then the modal.
	game.outro_seen = {}
	game.restart()
	game.load_level(0)
	game.on_room_pressed(7)
	game.on_room_pressed(7)
	await game.board.avatar.settled
	await process_frame
	check(game.is_won and game.outro!=null and game.modal==null,"Fresh completion plays the ending story")
	if game.outro != null:
		check(game.outro.pages.size()>=1,"Ending story has pages")
		game.outro.finish()
		await create_timer(0.8).timeout
	check(game.modal!=null,"Ending story hands over to the completion modal")
	game.close_modal()
	game.queue_free()
	await process_frame
	print("Scene integration: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
