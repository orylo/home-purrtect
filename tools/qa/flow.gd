extends SceneTree
## Routing smoke only: combat cheats are explicit, combat balance uses combat_probe.
var visited := {}
var clears := {}
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func buttons(n: Node) -> Array:
	var out := []
	if n is Button and n.is_visible_in_tree():
		out.append(n)
	for child in n.get_children():
		out.append_array(buttons(child))
	return out
func run() -> void:
	var g = root.get_node("GameState")
	g.new_game()
	g.cheats={"godmode":true,"enemy_oneshot":true,"enemy_count_mult":1.0}
	root.size=Vector2i(1560,720)
	change_scene_to_file("res://scenes/main.tscn")
	var done := false
	for frame in 60*1000:
		await process_frame
		var scene := current_scene
		if scene==null:
			continue
		if g.stage_minor>20:
			push_error("1-21 진입");failures+=1;break
		if scene.scene_file_path.ends_with("main.tscn"):
			visited[g.stage_minor]=true
			for e in get_nodes_in_group("enemies"):
				if not e.dead:
					e.take_damage(99999)
			var hud=scene.get_node("HUD")
			if hud.clear_panel.visible:
				clears[g.stage_minor]=true
				hud._on_clear_next()
				continue
		for button in buttons(scene):
			if button.text in ["건너뛰기","집으로"] or (button.text=="" and button.size.x>1000):
				button.pressed.emit()
		if scene.scene_file_path.ends_with("home.tscn"):
			if g.act1_complete() and g.act1_ending_seen:
				done=true;break
			if not g.act1_complete():
				change_scene_to_file("res://scenes/main.tscn")
		if frame%600==0:
			print("FLOW progress stage=",g.stage_minor," scene=",scene.scene_file_path)
	if not done or visited.size()!=20 or clears.size()!=20:
		push_error("20판 경로 미완료 visited=%s cleared=%s ending=%s"%[visited.keys(),clears.keys(),g.act1_ending_seen])
		failures+=1
	g.save_game()
	g.reset_progress()
	g.load_game()
	if not g.act1_complete() or not g.act1_ending_seen or g.stage_minor!=20:
		push_error("완결 세이브 복원 실패");failures+=1
	print("ACT1 FLOW ","OK" if failures==0 else "FAIL"," stages=",visited.size()," clears=",clears.size())
	paused=false
	if current_scene!=null:
		current_scene.queue_free()
	await process_frame
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
