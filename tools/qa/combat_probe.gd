extends SceneTree
## Diagnostic, not a promise that a human finds the game fun.
## Uses real Touch/attack/item/skill entry points, no health/damage cheats.
var results := []
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	var touch = root.get_node("Touch")
	g.reset_progress()
	g.mode = "dev"
	g.sandbox = false
	g.cheats["skip_events"] = true
	var active: bool = "--active" in OS.get_cmdline_user_args()
	root.size = Vector2i(1560,720)
	var only := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			only = int(arg.trim_prefix("--stage="))
	for stage in range(1,21):
		if only != 0 and stage != only:
			continue
		g.stage_minor = stage
		g._check_stage_unlocks()
		g.selected_job = "base" if stage<4 else "sheriff"
		g.equipped_grade = 2 if active and stage==20 else 1
		# The probe uses ordinary grade-1 gear to expose the baseline difficulty.
		g.owned_grades[g.selected_job] = [g.equipped_grade]
		g.owned_skills = (["warn_shot","shield"] if active and stage>=16 else ["warn_shot"]) if stage>=10 else []
		g.equipped_skills["sheriff"] = g.owned_skills.duplicate()
		g.owned_companions = ["dove"] if active and stage>=14 else []
		g.equipped_companion = "dove" if not g.owned_companions.is_empty() else ""
		g.selected_blessing = "atk" if active and stage>=6 else ""
		g.item_slots = ["milk","firecracker","mousetrap"]
		# Fixed diagnostic kit, explicitly separate from an economy playthrough.
		g.inventory["milk"] = 3 if stage>=8 else 0
		g.inventory["firecracker"] = 2 if stage>=8 else 0
		g.inventory["mousetrap"] = 2 if stage>=10 else 0
		var world = load("res://scenes/main.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		seed(5100+stage)
		var p = world.get_node("Player")
		for connection in p.died.get_connections():
			p.died.disconnect(connection.callable)
		var cleared := [false]
		world.get_node("Spawner").stage_cleared.connect(func():cleared[0]=true)
		var frames := 0
		while frames < 60*360 and not cleared[0] and not p._dead:
			frames += 1
			var closest: Node2D = null
			var distance := INF
			for e in get_nodes_in_group("enemies"):
				if not e.dead:
					var d := absf(e.position.x-p.position.x)
					if d < distance:
						distance=d; closest=e
			touch.move_axis=0
			touch.crouch_held=false
			touch.melee_held=closest != null and distance<270 and (not closest.is_air() or (active and (not p.on_ground or closest.air_height_now()<170)))
			touch.ranged_held=not touch.melee_held
			if closest != null and closest.boss_controller != null:
				var b = closest.boss_controller
				if b.pattern.state=="warn" and b.pattern.attack in ["charge","bite","tail"]:
					if b.pattern.progress()>0.7:
						touch.request_jump()
				elif b.pattern.state=="attack" and b.pattern.attack in ["charge","bite"] and b.pattern.phase==2:
					if b.pattern.elapsed>1.9:
						touch.request_jump()
				elif b.pattern.attack in ["dive","parts","oil","venom"] and b.pattern.state in ["warn","attack"]:
					touch.move_axis = 1.0 if p.position.x<450 else -1.0
				if b.pattern.state=="warn" and frames%45==0:
					world.get_node("HUD/ItemButton")._use(2)
			elif active and closest != null:
				if closest.position.x<p.position.x-200:
					touch.move_axis=-1
					touch.melee_held=false
					touch.ranged_held=false
				elif closest.is_air():
					if frames%75==0:
						touch.request_jump()
				elif distance>270 and p.position.x<820:
					touch.move_axis=1
					touch.ranged_held=false
					touch.melee_held=false
			elif closest != null and closest._id == "bat" and distance<500 and frames%90<20:
				touch.crouch_held=true
			if p.health < p.max_health-65:
				world.get_node("HUD/ItemButton")._use(0)
			if get_nodes_in_group("enemies").size()>=5 and frames%90==0:
				world.get_node("HUD/ItemButton")._use(1)
			if frames%60==0:
				world.get_node("HUD/SkillButton")._try(0)
				world.get_node("HUD/SkillButton")._try(1)
				world.get_node("HUD/CompanionButton")._try()
			await process_frame
		var row := {"stage":stage,"clear":cleared[0],"seconds":snappedf(frames/60.0,0.1),"hp":snappedf(p.health,0.1),"grade":g.equipped_grade,"job":g.selected_job}
		row["supplies_used"]={"milk":(3 if stage>=8 else 0)-int(g.inventory["milk"]),"firecracker":(2 if stage>=8 else 0)-int(g.inventory["firecracker"]),"mousetrap":(2 if stage>=10 else 0)-int(g.inventory["mousetrap"])}
		results.append(row)
		print("COMBAT ",JSON.stringify(row))
		paused=false
		touch.melee_held=false;touch.ranged_held=false;touch.move_axis=0
		world.queue_free()
		await process_frame
		for e in root.get_children():
			if e is AnimatedSprite2D:
				e.queue_free()
		await process_frame
	var path := "res://docs/reports/act1-combat-active.json" if active else "res://docs/reports/act1-combat-probe.json"
	if only != 0:
		path = "res://docs/reports/act1-animation-combat-%d.json" % only
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"\t"));file.close()
	print("COMBAT PROBE DONE ",results.size())
	await preload("res://tools/qa/finish.gd").finish(self)
