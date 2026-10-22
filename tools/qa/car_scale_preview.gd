extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	root.size=Vector2i(1560,877)
	var g=root.get_node("GameState");g.reset_progress();g.mode="dev";g.sandbox=true;g.stage_minor=10
	g.cheats["godmode"]=true;g.cheats["skip_events"]=true
	var design=root.get_node("Design")
	var world=load("res://scenes/main.tscn").instantiate();root.add_child(world);current_scene=world
	world.get_node("Spawner").set_process(false);world.get_node("Spawner").set_physics_process(false)
	var p=world.get_node("Player");p.set_physics_process(false)
	p.get_node("AnimatedSprite2D").pause()
	var gy:float=root.get_node("Layout").ground_y();p.position=Vector2(390,gy)
	var e=load("res://scenes/enemy.tscn").instantiate();e.def=root.get_node("Enemies").def_of("boss_fungus");world.add_child(e);e.set_physics_process(false)
	var b=e.boss_controller;b.pattern.state="recover";b.pattern.duration=100;b._car_land=Vector2(1000,gy);b.tick(0)
	e.anim.animation="idle";e.anim.frame=0;e.anim.pause()
	var overlay=CanvasLayer.new();overlay.layer=60;world.add_child(overlay)
	var label=design.label("현재 크기 · 100%","title",design.PAPER);label.position=Vector2(600,230);label.add_theme_stylebox_override("normal",design.card_box(design.INK,3,8));overlay.add_child(label)
	var captures:Array[Image]=[]
	for fraction in [1.0,0.85]:
		e.scale=Vector2.ONE*fraction*(1.7/float(e._size_mult)) # Keep the comparison relative to v0.0.204.
		label.text="현재 크기 · 100%" if fraction==1.0 else "차 + 펑거스 전체 · 85%"
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image();captures.append(im)
		im.save_png("res://docs/reports/act1-shots/car_scale_%d.png"%int(fraction*100))
	var out=Image.create(1560,1754,false,captures[0].get_format())
	out.blit_rect(captures[0],Rect2i(0,0,1560,877),Vector2i.ZERO)
	out.blit_rect(captures[1],Rect2i(0,0,1560,877),Vector2i(0,877))
	out.save_png("res://docs/reports/act1-shots/car_scale_100_vs_85.png")
	world.queue_free();await process_frame
	print("CAR SCALE PREVIEW OK (render only, production scale unchanged)")
	await preload("res://tools/qa/finish.gd").finish(self,0)
