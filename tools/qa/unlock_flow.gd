extends SceneTree
const Content=preload("res://scripts/unlock_content.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:call_deferred("run")
func buttons(n:Node)->Array:
	var out:=[]
	if n is Button and n.is_visible_in_tree():out.append(n)
	for child in n.get_children():out.append_array(buttons(child))
	return out
func run()->void:
	root.size=Vector2i(1560,720)
	var capture:bool="--capture" in OS.get_cmdline_user_args()
	var g=root.get_node("GameState")
	for stage in g.UNLOCK_STAGES:
		g.reset_progress();g.stage_minor=stage
		g.award_stage_clear(1)
		if stage==5:g.add_material("gem_pebble")
		g._check_stage_unlocks()
		# Simulate process shutdown on the result screen before advancing.
		g.save_game();g.reset_progress();g.load_game()
		change_scene_to_file("res://scenes/home.tscn")
		var card:=false
		for i in 600:
			await process_frame
			if current_scene==null:continue
			for button in buttons(current_scene):
				if button.text=="건너뛰기":button.pressed.emit()
				elif button.text==Content.offer(stage).action:card=true
			if card:break
		check(card,"restore opens story and action card stage %d"%stage)
		check(g.pending_unlock_stage()==0 and g.unlock_seen.has(stage),"story completion retained %d"%stage)
		if card:
			if capture and stage in [7,9,19,20]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://docs/reports/act1-shots/unlock_%d.png"%stage)
			for button in buttons(current_scene):
				if button.text==Content.offer(stage).action:
					button.pressed.emit();break
			for f in 5:await process_frame
			check(current_scene.scene_file_path=="res://scenes/%s.tscn"%Content.offer(stage).target,"unlock action destination %d"%stage)
			if Content.offer(stage).target=="shop":
				check(current_scene._tab==Content.offer(stage).tab,"shop tab focus %d"%stage)
			g.save_game();g.reset_progress();g.load_game()
			check(g.pending_unlock_stage()==0,"seen unlock stays finished after restart")
		if current_scene!=null:
			current_scene.queue_free();current_scene=null
		await process_frame
	root.get_node("Music").set_process(false)
	print("UNLOCK FLOW ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
