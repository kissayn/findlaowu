extends SceneTree

## Uses the real scene in an isolated, non-saving window for manual gesture QA.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game: Control = load("res://Main.tscn").instantiate()
	game.save_enabled = false
	root.add_child(game)
	game.sound_on = false
	game.motion_on = true
	DisplayServer.window_set_title("折间 · 交互验证（不保存进度）")
