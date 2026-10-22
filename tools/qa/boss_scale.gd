extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size = Vector2i(1560,877)
	var g = root.get_node("GameState")
	g.reset_progress(); g.mode = "dev"; g.sandbox = true
	g.cheats["godmode"] = true; g.cheats["skip_events"] = true
	var capture := "--capture" in OS.get_cmdline_user_args()
	for id in ["boss_fungus","boss_snake"]:
		g.stage_minor = 10 if id == "boss_fungus" else 20
		var world = load("res://scenes/main.tscn").instantiate()
		root.add_child(world); current_scene = world
		var e = load("res://scenes/enemy.tscn").instantiate()
		e.def = root.get_node("Enemies").def_of(id)
		world.add_child(e)
		e.set_physics_process(false)
		var b = e.boss_controller
		var gy: float = root.get_node("Layout").ground_y()
		var vp := Vector2(1560,877)
		e.position = Vector2(b._rest_x(vp),gy)
		b.pattern.state = "recover"; b.pattern.duration = 100
		if id == "boss_snake":
			b._snake_land = Vector2(vp.x*0.38,gy)
			b._target_x = b._snake_land.x
		b.tick(0)
		if id == "boss_fungus":
			var aim = world.get_node("Player")
			b._fire_nut(aim)
			var shots := get_nodes_in_group("boss_shots")
			check(not shots.is_empty(),"large car fires a projectile")
			if not shots.is_empty():
				var muzzle: Vector2 = e.position + e.anim.position + b.EMIT_OFFSET*e.anim.scale.x
				check(shots[-1].position.is_equal_approx(muzzle),"large car fires from measured muzzle")
			for shot in shots: shot.queue_free()
		var target: float = 1.445 if id == "boss_fungus" else 1.75
		print(id," gy=",gy," viewport=",e.get_viewport_rect().size," mult=",e._size_mult)
		check(e._size_mult >= target*0.95,"large boss scale within 5% at landscape 877px: " + id)
		check(gy - (335.0 if id == "boss_snake" else 296.0)*e._sprite_sc >= 83,"boss silhouette clears top HUD: " + id)
		var shape = e.get_node("Hitbox/CollisionShape2D").shape
		check(shape.size.x > e._body_r*(1.7 if id == "boss_fungus" else 1.2),"incoming-shot car/body or snake/head hitbox: " + id)
		var player = world.get_node("Player")
		var face: float = (-b.CAR_CONTACT_X["charge"] if id == "boss_fungus" else -55.0)*e._sprite_sc
		player.position = Vector2(e.position.x+face,gy)
		check(b._contact_hits(player,gy),"grounded player intersects chassis/jaw")
		player.position.y -= 106
		check(not b._contact_hits(player,gy),"jump clears enlarged boss sweep")
		player.position.x = e.position.x + 300*e._sprite_sc; player.position.y = gy
		check(not b._contact_hits(player,gy),"distant player safe from enlarged boss")
		player.position = Vector2(350,gy)
		player.set_physics_process(false)
		if capture:
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			var path := "res://docs/reports/act1-shots/boss_large_%s.png" % id
			root.get_texture().get_image().save_png(path)
			var h = load("res://scripts/boss_attack.gd").new()
			h.boss = e; h.x = 620; h.width = 300
			h.kind = "parts" if id == "boss_fungus" else "tail"
			h.warning = 0; h._time = 0.16; h.active = 100
			world.add_child(h); h.set_physics_process(false)
			await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://docs/reports/act1-shots/boss_large_%s_attack.png" % id)
		# Smaller screens keep the whole silhouette beneath the top HUD too.
		root.size = Vector2i(1560,720)
		var small = load("res://scenes/enemy.tscn").instantiate()
		small.def = root.get_node("Enemies").def_of(id); world.add_child(small)
		var small_gy: float = root.get_node("Layout").ground_y()
		check(small_gy - (335.0 if id == "boss_snake" else 296.0)*small._sprite_sc >= 83.0,"short-screen boss clears HUD")
		root.size = Vector2i(1560,877)
		world.queue_free(); await process_frame
	print("BOSS SCALE ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
