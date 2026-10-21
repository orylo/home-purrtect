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
	g.mode = "dev"
	g.difficulty = 1.0
	for id in ["boss_fungus","boss_snake"]:
		var world := Node2D.new()
		root.add_child(world)
		var e = load("res://scenes/enemy.tscn").instantiate()
		e.def = root.get_node("Enemies").def_of(id)
		e.position = Vector2(1300,500)
		world.add_child(e)
		check(e.boss_controller != null, "보스 컨트롤러 연결")
		var hp: float = e.health
		e.take_damage(10)
		check(e.health == hp - 10, "반격 가능한 진입 상태 피해")
		e.boss_controller.pattern.state = "warn"
		e.take_damage(10)
		check(e.health == hp - 10, "보스 예고 중 무적")
		e.apply_stun(3.0)
		e.take_damage(10)
		check(e.health==hp-20,"보스도 쥐덫에 묶이면 반격 가능")
		e.boss_controller.tick(1.0)
		check(e._stun_timer==2.0 and e.boss_controller.pattern.state=="warn","보스 패턴도 스턴 동안 정지")
		e._stun_timer=0
		e.boss_controller.pattern.state = "recover"
		e.take_damage(hp*0.6)
		e.boss_controller.tick(1.0/60.0)
		check(e.boss_controller.pattern.phase == 2, "실전 체력 연동 2페이즈")
		e.boss_controller.pattern.state = "warn"
		e.boss_controller.pattern.attack = "dive"
		e.boss_controller._begin_warning(Vector2(1560,720))
		check(get_nodes_in_group("boss_attacks").size() > 0, "예고 장판 생성")
		e.boss_controller.pattern.state = "recover"
		e.take_damage(99999)
		await process_frame
		check(e.dead, "보스 처치")
		check(get_nodes_in_group("boss_attacks").size() == 0, "보스 사망 뒤 위험 정리")
		world.queue_free()
		await process_frame
	for frame in 180:
		await process_frame
	print("BOSS COMBAT ","OK" if failures == 0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures == 0 else 1)
