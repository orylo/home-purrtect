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
	var world := Node2D.new(); root.add_child(world)
	var source = load("res://scenes/main.tscn").instantiate()
	var p = source.get_node("Player").duplicate(); source.free(); world.add_child(p)
	p.set_physics_process(false)
	var e = load("res://scenes/enemy.tscn").instantiate()
	e.def = root.get_node("Enemies").def_of("boss_fungus"); world.add_child(e)
	e.set_physics_process(false)
	var b = e.boss_controller
	for animation in ["drive","brake","reverse","breakdown","shoot","recover"]:
		check(e.anim.sprite_frames.has_animation(animation),"installed car animation: " + animation)
		if e.anim.sprite_frames.has_animation(animation):
			check(e.anim.sprite_frames.get_frame_count(animation) == 6,"six poses in " + animation)
			for frame in 6:
				check(e.anim.sprite_frames.get_frame_texture(animation,frame) != null,"imported pose texture " + animation)
	var clock = load("res://scripts/boss_pattern.gd").new("boss_fungus")
	var seen := {}
	var recoveries := 0
	for i in 60 * 180:
		if clock.step(1.0/60.0, 1.0 if i < 4500 else 0.4):
			if clock.state == "warn":
				check(clock.duration >= 0.8,"car warnings >= 0.8s in both phases")
			if clock.state == "attack": seen[clock.attack] = true
			if clock.state == "recover":
				recoveries += 1
				check(clock.duration == (6.0 if recoveries % 3 == 0 else 4.0),"every third attack overheats for six seconds")
				check(clock.get("car_heat") == recoveries % 3,"overheat resets heat after three attacks")
	for attack in ["charge","brake","reverse","nuts","parts"]:
		check(seen.has(attack),"distinct car mechanic: " + attack)
	if not b.has_method("_car_transition"):
		check(false,"car has locked transitions independent of snake")
	else:
		var vp := Vector2(1560,877)
		var gy: float = root.get_node("Layout").ground_y()
		for attack in ["charge","brake","reverse"]:
			p.position = Vector2(680,gy)
			b.pattern.attack = attack; b.pattern.state = "warn"; b.pattern.duration = 1.1
			b._car_transition(vp,gy,p)
			var land: Vector2 = b._car_land
			b._car_tick(0.5,vp,gy,p,0)
			check(e.position.x > vp.x or e.position.x < 0,"ram warning stays offscreen")
			b.pattern.state = "attack"; b._car_transition(vp,gy,p)
			p.position.x = 950
			b._car_tick(0.6,vp,gy,p,0)
			check(b._car_land == land,"ram endpoint locked before player moves")
			check(e.anim.flip_h == (b._car_side > 0 if attack == "reverse" else b._car_side < 0),"rear leads reverse, nose leads forward")
			check(e.anim.frame == b.CAR_CONTACT_FRAMES[attack],"damage locks measured contact pose")
			p.position = Vector2(e.position.x - b._car_side*float(b.CAR_CONTACT_X[attack])*e._sprite_sc,gy)
			check(b._car_contact_hits(p,gy),"active bumper intersects grounded player")
			p.health = p.max_health
			var before_contact: float = p.health
			b._fired = 0
			b._car_tick(0.6,vp,gy,p,0)
			check(p.health == before_contact-e.damage,"actual grounded ram damage on contact pose")
			b._car_tick(0.6,vp,gy,p,0)
			check(p.health == before_contact-e.damage,"one ram cannot deal repeated contact damage")
			p.position.y -= 106
			check(not b._car_contact_hits(p,gy),"jump clears low ram")
			var airborne_hp: float = p.health
			b._fired = 0
			b._car_tick(0.6,vp,gy,p,0)
			check(p.health == airborne_hp,"jump takes no actual ram damage")
			b.pattern.state = "recover"; b._car_transition(vp,gy,p)
			b._car_tick(0.9,vp,gy,p,0.1)
			var recovery: Vector2 = e.position
			p.position.x = 200
			b._car_tick(0.95,vp,gy,p,0.1)
			check(e.position == recovery,"recovery target does not chase player")
			b.pattern.state = "retreat"; b._car_transition(vp,gy,p)
			var hp: float = p.health
			b._car_tick(0.5,vp,gy,p,0.1)
			check(p.health == hp,"exit is harmless")
		# Every actual bumper contact belongs to the painted corridor, even
		# when the requested stop is clamped near either viewport edge.
		for attack in ["charge","brake","reverse"]:
			for side in [-1.0,1.0]:
				for target in [120.0,vp.x-120.0]:
					b._car_side = side
					p.position = Vector2(target,gy)
					b.pattern.attack = attack; b.pattern.state = "warn"; b.pattern.duration = 1.05
					b._car_transition(vp,gy,p); b._begin_warning(vp)
					var h = get_nodes_in_group("boss_attacks")[-1]
					check(h.warning > b.pattern.duration,"corridor warning persists through harmless preparation")
					b.pattern.state = "attack"; b._car_transition(vp,gy,p)
					for i in 10:
						b._car_tick(0.35+float(i)/10.0*0.43,vp,gy,null,0)
						var bumper: float = e.position.x-side*b.CAR_CONTACT_X[attack]*e._sprite_sc
						var left: float = maxf(0.0,bumper-75.0*e._sprite_sc)
						var right: float = minf(vp.x,bumper+75.0*e._sprite_sc)
						if left <= right:
							check(left >= h.x-h.width*0.5-0.1 and right <= h.x+h.width*0.5+0.1,"complete swept contact footprint is warned")
					h.free()
		# Recovery repairs the animation after receiving the player's hit pose.
		b.pattern.state = "recover"; b.pattern.elapsed = 0; b.pattern.duration = 4.0
		b.pattern.overheated = false
		e.anim.animation = "hit"; e.anim.stop()
		b.tick(0)
		check(e.anim.animation == "recover","normal recovery restores its loop after hit animation")
		# All three marked lanes hurt; an entire fourth corridor stays empty.
		for serial in 4:
			b._car_serial = serial
			b.pattern.attack = "parts"; b.pattern.state = "warn"; b.pattern.duration = 1.2
			b._begin_warning(vp)
			var hazards := get_nodes_in_group("boss_attacks")
			check(hazards.size() == 3,"parts marks exactly three separate lanes")
			p.position = Vector2(vp.x * (float(serial)+0.5)/4.0,gy)
			p.health = p.max_health
			for h in hazards:
				h._physics_process(h.warning+0.16)
			check(p.health == p.max_health,"unmarked parts corridor is safe")
			for h in hazards: h.free()
		# No phantom bumper damage from the directional floor warning itself.
		b.pattern.attack = "reverse"; b._begin_warning(vp)
		for h in get_nodes_in_group("boss_attacks"):
			p.position.x = h.x
			var hp: float = p.health
			h._physics_process(h.warning+0.01)
			check(p.health == hp,"entry arrows are warning only")
			h.free()
		for phase in [1,2]:
			b.pattern.state = "attack"; b.pattern.attack = "nuts"; b.pattern.phase = phase
			b._fired = 0
			for i in 145: b._car_tick(float(i)/145.0,vp,gy,p,0)
			var shots := get_nodes_in_group("boss_shots")
			check(shots.size() == (3 if phase == 2 else 2),"actual nuts count varies by phase")
			for shot in shots: shot.free()
		# Retained shoot art must mirror its measured nozzle when firing from left.
		p.position = Vector2(700,gy)
		for flipped in [false,true]:
			e.anim.flip_h = flipped
			b._fire_nut(p)
			var shots := get_nodes_in_group("boss_shots")
			var offset: Vector2 = b.EMIT_OFFSET * e.anim.scale.x
			if flipped: offset.x = -offset.x
			check(shots[-1].position.is_equal_approx(e.position + e.anim.position + offset),"nut comes from mirrored muzzle")
			shots[-1].queue_free()
	world.queue_free(); await process_frame
	print("CAR RENEWAL ","OK" if failures == 0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures == 0 else 1)
