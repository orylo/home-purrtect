extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	if not "--smoke" in OS.get_cmdline_user_args():quit(1);return
	root.size=Vector2i(1560,456)
	var board=load("res://scripts/pearl_window.gd").new()
	board.size=Vector2(1560,456);root.add_child(board);board.set_process(false)
	var out="res://build/pearl-window-preview";DirAccess.make_dir_recursive_absolute(out)
	for i in 36:
		board.mood="neutral";board._gesture_until=0;board._speaking_until=0
		if i<12:board._time=float(i)/10.0
		elif i<24:board._time=float(i-12)/10.0;board._speaking_until=10
		else:board._time=float(i-24)/12.0;board._gesture_until=1
		board._update_texture();board.queue_redraw()
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/%02d.png"%i)
	print("PEARL WINDOW PREVIEW OK")
	await preload("res://tools/qa/finish.gd").finish(self,0)
