extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	g.reset_progress(); g.mode="dev"; g.sandbox=true
	g.selected_job="sheriff"; g.equipped_grade=1; g.cheats={}
	for sid in ["warn_shot","shield","support","sweep","wax","plates","discord","lullaby","encore"]:
		var world := Node2D.new(); root.add_child(world); current_scene=world
		var source=load("res://scenes/main.tscn").instantiate()
		var p=source.get_node("Player").duplicate(); source.free(); world.add_child(p)
		p.set_physics_process(false); p.position=Vector2(400,root.get_node("Layout").ground_y())
		p.health=1000; p.max_health=1000
		var targets: Array=[]
		for x in [650,200]:
			var e=load("res://scenes/enemy.tscn").instantiate()
			e.def=root.get_node("Enemies").def_of("gray"); world.add_child(e)
			e.position=Vector2(x,p.position.y); e.health=2000; e.max_health=2000
			e.set_physics_process(false); e._walking=true; e._phase_timer=10; targets.append(e)
		var skill=load("res://scripts/skill_button.gd").new(); world.add_child(skill)
		skill._activate(sid)
		if "--capture" in OS.get_cmdline_user_args():
			await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/purrtect_skill_%s.png" % sid)
		var front=targets[0]; var back=targets[1]
		match sid:
			"warn_shot":
				check(front.health==1999 and front._stun_timer>2.4,"warning shot damages and stops approaching enemy")
				check(back.health==2000 and back._stun_timer==0,"warning shot preserves enemies behind player")
			"shield":
				p.take_damage(100)
				check(is_equal_approx(p.health,940),"shield reduces an actual 100 damage hit to 60")
			"support":
				check(front.health==2000 and back.health==2000,"support does not hit at request time")
				await create_timer(0.5).timeout
				check(front.health==2000,"support still waiting at half second")
				await create_timer(0.6).timeout
				check(front.health==1940 and back.health==1940,"support hits both sides after its one second delay")
			"sweep":
				check(front.health==1970 and back.health==2000,"sweep damages only forward enemies")
				var before: float=front.position.x
				front._physics_process(0.05)
				check(front.position.x>before,"sweep actually pushes enemy back against its advance")
			"wax":
				await physics_frame; await physics_frame
				front._physics_process(0.02)
				var slowed: float=absf(front.velocity.x)
				front._eslow_timer=0; front._physics_process(0.02)
				check(slowed<absf(front.velocity.x)*0.5,"wax reduces actual enemy movement by 60 percent")
				check(back._eslow_timer==0,"wax does not affect enemies behind player")
				back.position.x=800
				await create_timer(0.25).timeout
				check(back._eslow_timer>0,"wax catches a grounded enemy entering later")
				var flying=load("res://scenes/enemy.tscn").instantiate()
				flying.def=root.get_node("Enemies").def_of("bat"); world.add_child(flying)
				flying.position=Vector2(600,p.position.y); flying.set_physics_process(false)
				await create_timer(0.25).timeout
				check(flying._eslow_timer==0,"wax ignores airborne enemy inside horizontal zone")
				check(front.health==2000 and back.health==2000,"wax deals no invented damage")
				await create_timer(3.6).timeout
				check(get_nodes_in_group("skill_wax").is_empty(),"wax zone expires after four seconds")
				front._eslow_timer=0; await create_timer(0.25).timeout
				check(front._eslow_timer==0,"expired wax never reapplies slow")
			"plates":
				check(front.health==2000 and back.health==2000,"plates never deal instant global damage")
				check(get_nodes_in_group("skill_plates").size()==5,"plate storm spawns five physical plates")
				var flying=load("res://scenes/enemy.tscn").instantiate()
				flying.def=root.get_node("Enemies").def_of("bat"); world.add_child(flying)
				flying.position=Vector2(750,p.position.y); flying.health=2000; flying.max_health=2000
				flying._air_phase=0; flying._physics_process(0); flying.set_physics_process(false)
				await create_timer(0.8).timeout
				check(front.health<2000 and fmod(2000-front.health,25)==0,"real forward plate collision deals 25 per hit")
				check(flying.health<2000,"upward plate fan hits real airborne hitbox")
				check(back.health==2000,"forward plates preserve enemy behind player")
			"discord": check(front.health==1965 and back.health==2000 and front._eslow_timer>1.4,"discord damage and brief slow affect only forward enemies")
			"lullaby":
				var before: float=front.position.x
				front._physics_process(0.05)
				check(is_equal_approx(front.position.x,before) and front.health==2000,"lullaby stops movement without damage")
			"encore":
				root.get_node("Touch").move_axis=1
				p._physics_process(0.02)
				var boosted: float=p.velocity.x
				root.get_node("Touch").melee_held=true
				p._fire_timer=0; p._handle_attack()
				var boosted_interval: float=p._fire_timer
				p._encore_t=0; p._fire_timer=0; p._handle_attack()
				check(is_equal_approx(boosted_interval*1.4,p._fire_timer),"encore increases actual attack frequency by 40 percent")
				root.get_node("Touch").melee_held=false; p._committed_anim=""
				p._physics_process(0.02)
				check(is_equal_approx(boosted,p.velocity.x*1.2),"encore increases actual movement speed by 20 percent")
				root.get_node("Touch").move_axis=0
		world.queue_free(); await process_frame
	for i in 60: await process_frame
	print("SKILLS ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
