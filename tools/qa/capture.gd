extends SceneTree
var _scene: Node
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	g.reset_progress()
	g.mode = "dev"
	g.sandbox = true
	g.stage_minor = 20
	g.cleared_stages = range(1,21)
	g.act1_ending_seen = true
	g.owned_grades = {"base":[1],"sheriff":[2],"maid":[1],"jazz":[1]}
	g.unlocked_jobs = ["base","sheriff","maid","jazz"]
	g.selected_job = "sheriff"
	g.equipped_grade = 2
	g.coins = 1200
	g.cheats["godmode"] = true
	g.cheats["skip_events"] = true
	g.coachmark_seen = ["prep","pearl","max","skill","dove"]
	var shot := "home"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
	root.size = Vector2i(1560,720)
	if shot in ["home","pearl","maxtalk","select","stagemap","prologue","shop"]:
		_scene = load("res://scenes/%s.tscn" % shot).instantiate()
	elif shot.begins_with("cut_") or shot.begins_with("story_"):
		_scene = Node2D.new()
	else:
		g.stage_minor = 10 if shot=="boss_fungus" else 20
		_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	current_scene = _scene
	if shot.begins_with("boss_"):
		var enemy = load("res://scenes/enemy.tscn").instantiate()
		enemy.def = root.get_node("Enemies").def_of(shot)
		enemy.position = Vector2(1100,root.get_node("Layout").ground_y())
		_scene.add_child(enemy)
		enemy.boss_controller.pattern.state = "recover"
		enemy.boss_controller.pattern.duration = 100
	elif shot.begins_with("cut_") or shot.begins_with("story_"):
		var board = load("res://scripts/cinematic_board.gd").new()
		board.size = Vector2(1560,720)
		_scene.add_child(board)
		var desc := {"cut_sheriff":"궤짝을 열고 보안관이 된 치즈","cut_pearl":"펄이 활짝 웃는다","cut_max":"맥스의 수레","cut_finale":"신문 한 장"}
		board.setup(desc.get(shot,"치와와"),3)
	if shot.begins_with("story_"):
		var story=load("res://scripts/story_player.gd").new()
		_scene.add_child(story)
		var page={"img":"펄이 활짝 웃으며 조약돌을 받는다","line":"펄 : 어머…! 저에게…?"}
		if shot=="story_max":
			page={"img":"맥스가 수레의 물건을 보여준다","line":"맥스 : 쓸 만한 건 잔뜩 모아뒀지."}
		story.play([page])
	for i in (90 if shot.begins_with("story_") else 45):
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://docs/reports/act1-shots/%s.png" % shot
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	root.get_texture().get_image().save_png(path)
	print("CAPTURE OK ",path)
	if shot.begins_with("story_"):
		for node in _scene.get_children():
			if node.get_script() == load("res://scripts/story_player.gd"):
				node._cut_skip = true
				# Release the page coroutine through its public skip control.
				for layer in node.get_children():
					for button in layer.get_children():
						if button is Button and button.text == "건너뛰기":
							button.pressed.emit()
		await create_timer(0.15).timeout
	await preload("res://tools/qa/finish.gd").finish(self)
