extends SceneTree
var failures:=0
func _initialize() -> void:
	call_deferred("run")
func buttons(n:Node) -> Array:
	var a:=[]
	if n is Button and n.is_visible_in_tree():a.append(n)
	for c in n.get_children():a.append_array(buttons(c))
	return a
func run() -> void:
	var g=root.get_node("GameState")
	for choice in ["집으로","다시 도전"]:
		g.reset_progress();g.mode="player";g.sandbox=true;g.coins=321;g.stage_minor=4
		g.coachmark_seen=["prep"]
		change_scene_to_file("res://scenes/main.tscn")
		await process_frame;await process_frame
		var world=current_scene
		world.get_node("Player").take_damage(99999)
		var clicked:=false
		for frame in 600:
			await process_frame
			for b in buttons(world):
				if b.text=="건너뛰기":b.pressed.emit()
				if b.text==choice:b.pressed.emit();clicked=true
			if clicked:break
		await process_frame;await process_frame
		var expected: String="home.tscn" if choice=="집으로" else "main.tscn"
		if not clicked or not current_scene.scene_file_path.ends_with(expected) or g.coins!=321 or g.stage_minor!=4:
			push_error("게임오버 선택/자산 보존 실패: "+choice);failures+=1
		paused=false
		current_scene.queue_free();await process_frame
	print("GAMEOVER ","OK" if failures==0 else "FAIL")
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
