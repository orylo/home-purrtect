extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.get_node("GameState").mode = "dev"
	var world := Node2D.new(); root.add_child(world)
	var e = load("res://scenes/enemy.tscn").instantiate()
	e.def = root.get_node("Enemies").def_of("boss_fungus"); world.add_child(e)
	e.set_physics_process(false)
	var b = e.boss_controller
	if b.get("_car_tells") == null:
		check(false,"car has dedicated harmless tells")
	else:
		var view = b._car_tells
		var events: Array[String] = []
		view.cue_played.connect(func(name: String): events.append(name))
		var vp: Vector2 = e.get_viewport_rect().size
		var gy: float = root.get_node("Layout").ground_y()
		for attack in ["charge","brake","reverse"]:
			b.pattern.attack = attack; b.pattern.state = "warn"; b.pattern.elapsed = 0; b.pattern.duration = 20
			b._car_transition(vp,gy,null)
			b.tick(0.02)
			check(e.anim.animation == ("drive" if attack == "charge" else attack),"distinct anticipation pose: " + attack)
			check(e.anim.frame < 2,"anticipation uses harmless poses")
			check(view.edge_kind == attack,"offscreen warning names the maneuver")
			if attack == "reverse":
				var count := events.count("car_reverse")
				for i in 60: b.tick(1.0/60.0)
				check(events.count("car_reverse") >= count+2,"rear warning repeats on combat clock")
				var before := events.size()
				var clock: float = view.clock
				e._stun_timer = 1.0
				b.tick(0.2)
				check(view.clock == clock and events.size() == before,"stun freezes steam and rear beep")
				check(view.audio_paused,"stun pauses a currently sounding cue")
				e._stun_timer = 0
				b.tick(0.01)
				check(not view.audio_paused,"audio resumes with combat")
			b.pattern.state = "attack"; b.pattern.elapsed = 0; b.pattern.duration = 2.4
			b._car_transition(vp,gy,null)
			b.tick(0.9)
			b.tick(0)
		check(events.count("car_brake") == 1,"brake screech occurs once at its contact pose")
		check(events.count("car_engine") == 1,"charge has its own engine cue")
		b.pattern.state = "recover"; b.pattern.duration = 6; b.pattern.elapsed = 0
		for heat in 4:
			b.pattern.car_heat = heat
			b.pattern.overheated = heat == 3
			b.tick(0.01)
			check(view.heat_level == heat,"steam follows engine heat")
			check(view.puff_count() == [0,2,3,5][heat],"progressive, bounded harmless steam")
		var frozen: float = view.clock
		var before_pause := events.size()
		e.set_physics_process(true)
		paused = true
		await process_frame
		check(view.clock == frozen and events.size() == before_pause,"tree pause freezes steam and cue scheduling")
		check(not view.can_process(),"car audio and visuals inherit tree pause")
		paused = false
		check(view.get_children().all(func(child): return child is AudioStreamPlayer),"steam has no damage or collision nodes")
	world.queue_free(); await process_frame
	print("CAR TELLS ","OK" if failures == 0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures == 0 else 1)
