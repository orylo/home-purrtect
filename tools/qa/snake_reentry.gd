extends SceneTree
var failures := 0
class Dummy extends Node2D:
	var damage := 0.0
	func take_damage(amount: float) -> void:
		damage += amount
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.get_node("GameState").mode = "dev"
	var world := Node2D.new()
	root.add_child(world)
	var p := Dummy.new()
	p.add_to_group("player")
	world.add_child(p)
	var e = load("res://scenes/enemy.tscn").instantiate()
	e.def = root.get_node("Enemies").def_of("boss_snake")
	world.add_child(e)
	e.set_physics_process(false)
	var c = e.boss_controller
	var vp: Vector2 = e.get_viewport_rect().size
	var gy: float = root.get_node("Layout").ground_y()
	p.position = Vector2(vp.x * 0.4, gy)
	for side in [-1.0, 1.0]:
		for attack in ["bite", "tail", "dive"]:
			c._snake_side = side
			c.pattern.attack = attack
			c.pattern.state = "warn"
			c._snake_transition(vp, gy, p)
			check(e.position.x < 0.0 if side < 0.0 else e.position.x > vp.x, "Entry warning must be offscreen")
			var target: float = c._target_x
			p.position.x += 250.0
			c._snake_tick(0.7, vp, gy, p)
			check(c._target_x == target, "Warning must lock target")
			c.tick(0.001)
			check(c._hint.text.contains("위에서" if attack == "dive" else ("왼쪽" if side < 0.0 else "오른쪽")), "Warning must name the entry side")
			c.pattern.state = "attack"
			c._snake_transition(vp, gy, p)
			p.position = Vector2(target, gy)
			var hp: float = p.damage
			c._snake_tick(0.49, vp, gy, p)
			check(p.damage == hp, "Travel cannot damage before contact frame")
			p.position.y = gy - 130.0 if attack != "dive" else gy
			p.position.x = target if attack != "dive" else target + 200.0
			c._snake_tick(0.51, vp, gy, p)
			check(p.damage == hp, "Jump low entry or leave overhead lane")
			c._snake_struck = false
			p.position = Vector2(target, gy)
			c._snake_tick(0.51, vp, gy, p)
			check(p.damage > hp, "Contact frame must hit grounded target")
			var contact_pixel: float = c.SNAKE_CONTACT_X[attack]
			var visible_contact: float = e.position.x + e.anim.position.x + (contact_pixel-384.0)*e._sprite_sc*side
			check(absf(visible_contact-target)<1.0,"Measured jaw/tail pixel matches warning target from either side")
			check(e.anim.frame==3,"Damage uses measured contact frame3")
			if attack == "dive":
				c._snake_struck=false
				p.position.y=gy-141.0*e._sprite_sc
				var before_air:float=p.damage
				c._snake_tick(0.51,vp,gy,p)
				check(p.damage==before_air,"No phantom 500px damage column above visible jaw")
				p.position.y=gy
			var once: float = p.damage
			c._snake_tick(0.6, vp, gy, p)
			check(p.damage == once, "Single strike cannot repeatedly damage")
	c.pattern.state = "attack"
	c.pattern.elapsed = 0.7
	e._stun_timer = 1.0
	var before: Vector2 = e.position
	c.tick(0.1)
	check(c.pattern.elapsed == 0.7 and e.position == before, "Stun freezes travel and contact clock")
	c.pattern.state = "attack"
	c.pattern.elapsed = c.pattern.duration
	c.pattern.step(0.01, 1.0)
	check(c.pattern.state == "recover" and c.pattern.duration == 4.0, "Recovery lasts four seconds")
	e.set_physics_process(true)
	paused = true
	var frozen: float = c.pattern.elapsed
	await process_frame
	check(c.pattern.elapsed == frozen, "Tree pause freezes the pattern")
	paused = false
	world.queue_free()
	await process_frame
	print("SNAKE REENTRY ", "OK" if failures == 0 else "FAIL", " failures=", failures)
	await preload("res://tools/qa/finish.gd").finish(self, 0 if failures == 0 else 1)
