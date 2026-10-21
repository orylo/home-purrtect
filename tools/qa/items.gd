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
	g.reset_progress()
	g.mode = "dev"
	g.coins = 10000
	g.unlocked_jobs = ["base","sheriff","maid","jazz"]
	check(not g.can_buy_skill("warn_shot"), "스킬 만남 전 잠금")
	g.stage_minor = 18
	g._check_stage_unlocks() # Progress grants real sheriff gear, not only shop visibility.
	check(g.can_buy_skill("support"), "1-17 뒤 셋째 스킬 판매")
	g.stage_minor = 9
	check(not g.can_buy_consumable("mousetrap"), "쥐덫 1-9 전 잠금")
	g.stage_minor = 9
	g.award_stage_clear()
	check(g.inventory["mousetrap"] == 1, "1-9 쥐덫 1개 선물")
	g.award_stage_clear()
	check(g.inventory["mousetrap"] == 1, "쥐덫 선물 중복 금지")
	var world := Node2D.new()
	root.add_child(world)
	var main = load("res://scenes/main.tscn").instantiate()
	var player = main.get_node("Player").duplicate()
	main.free()
	world.add_child(player)
	var items = load("res://scripts/item_button.gd").new()
	world.add_child(items)
	g.inventory["milk"] = 8
	g.item_slots = ["milk","milk",""]
	items._ready()
	for i in 6:
		player.health = 1
		items._cd = [0.0,0.0,0.0]
		items._use(i%2)
		if i==0:
			check(player.health==71,"우유 체력 70 회복")
	check(g.inventory["milk"] == 3, "같은 종류 중복슬롯도 한 판 5개만 사용")
	check(player.health == 1, "여섯 번째 우유는 사용되지 않음")
	var e = load("res://scenes/enemy.tscn").instantiate()
	e.def=root.get_node("Enemies").def_of("gray")
	e.position=player.position+Vector2(120,0)
	world.add_child(e)
	e.health=500
	e.max_health=500
	g.item_slots=["bomb","pepper","mousetrap"]
	for id in g.item_slots:
		g.inventory[id]=1
	items._ready()
	items._cd=[0.0,0.0,0.0]
	items._use(0)
	check(e.health==380,"폭탄은 실제 적에게 고정 피해 120")
	items._use(1)
	check(e._eslow_timer==5 and e._eslow_factor==0.5,"후추통 5초 50% 둔화")
	items._use(2)
	var traps := get_nodes_in_group("traps")
	check(traps.size()==1,"쥐덫은 바닥에 설치")
	traps[0]._physics_process(1.0/60.0)
	check(e._stun_timer==3.0,"쥐덫 밟으면 3초 고정")
	world.queue_free()
	await process_frame
	print("ITEMS ","OK" if failures == 0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures == 0 else 1)
