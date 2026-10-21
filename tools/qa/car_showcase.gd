extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size=Vector2i(1560,877)
	var g=root.get_node("GameState")
	g.reset_progress();g.mode="dev";g.sandbox=true;g.stage_minor=10
	g.cheats["godmode"]=true;g.cheats["skip_events"]=true
	var world=load("res://scenes/main.tscn").instantiate()
	root.add_child(world);current_scene=world
	world.get_node("Spawner").set_process(false);world.get_node("Spawner").set_physics_process(false)
	var e=load("res://scenes/enemy.tscn").instantiate()
	e.def=root.get_node("Enemies").def_of("boss_fungus");world.add_child(e);e.set_physics_process(false)
	var b=e.boss_controller
	var p=world.get_node("Player");p.set_physics_process(false)
	var vp=Vector2(1560,877);var gy:float=root.get_node("Layout").ground_y()
	p.position=Vector2(500,gy)
	if "--record" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("/tmp/purrtect-car-v4")
		for i in 60*53:
			b.tick(1.0/60.0)
			await process_frame
			if i%10==0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/purrtect-car-v4/%04d.png"%(i/10))
	else:
		for a in ["charge","brake","reverse","nuts","parts"]:
			for h in get_nodes_in_group("boss_attacks"):h.queue_free()
			for h in get_nodes_in_group("boss_shots"):h.queue_free()
			await process_frame
			b._car_side=1.0;b.pattern.attack=a;b.pattern.state="warn";b.pattern.duration=1.2;b.pattern.elapsed=0
			b._car_transition(vp,gy,p);b._begin_warning(vp);b.tick(0)
			await snap(a+"_warning")
			b.pattern.state="attack";b.pattern.duration=b.pattern.CAR_DURATIONS[a];b._car_transition(vp,gy,p)
			b.pattern.elapsed=b.pattern.duration*0.65;b.tick(0)
			await snap(a+"_contact")
			for h in get_nodes_in_group("boss_attacks"):h.queue_free()
			await process_frame
			b.pattern.state="recover";b.pattern.duration=6;b.pattern.elapsed=1.5;b.pattern.overheated=true
			b._car_transition(vp,gy,p);b.tick(0)
			await snap(a+"_overheat")
	world.queue_free();await process_frame
	print("CAR SHOWCASE OK")
	await preload("res://tools/qa/finish.gd").finish(self,0)
func snap(id:String) -> void:
	for i in 2:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/reports/act1-shots/car_v4_"+id+".png")
