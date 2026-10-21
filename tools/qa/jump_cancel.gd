extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	g.mode="dev"
	var src = load("res://scenes/main.tscn").instantiate()
	var p = src.get_node("Player").duplicate()
	src.free()
	root.add_child(p)
	p._committed_anim = "shoot"
	p._ranged_pending = 0.4
	root.get_node("Touch").request_jump()
	p._physics_process(1.0/60.0)
	var ok: bool = p._jump_state in ["prep","air"] and p._ranged_pending < 0
	if not ok:
		push_error("점프는 발사 대기 중에도 공격을 취소하고 시작해야 함")
	p.queue_free()
	print("JUMP CANCEL ","OK" if ok else "FAIL")
	await preload("res://tools/qa/finish.gd").finish(self,0 if ok else 1)
