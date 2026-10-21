extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size=Vector2i(1280,800)
	var g=root.get_node("GameState")
	g.reset_progress();g.mode="dev";g.stage_minor=8;g.cleared_stages=range(1,8)
	g.coachmark_seen=["prep","pearl","max","skill","dove"]
	var home=load("res://scenes/home.tscn").instantiate()
	root.add_child(home)
	await process_frame
	var vp:Vector2=home.get_viewport_rect().size
	var failures:=0
	for b in home.get_children():
		if b is TextureButton:
			var r:Rect2=b.get_rect()
			if r.position.x<0 or r.end.x>vp.x or r.position.y<0 or r.end.y>vp.y:
				push_error("홈 아이콘 화면 밖: "+str(r)+" viewport="+str(vp));failures+=1
	home.queue_free();await process_frame
	print("HOME BOUNDS ","OK" if failures==0 else "FAIL")
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
