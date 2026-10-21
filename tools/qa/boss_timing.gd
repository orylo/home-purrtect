extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1;push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g=root.get_node("GameState")
	g.reset_progress();g.mode="dev"
	var world:=Node2D.new();root.add_child(world)
	var source=load("res://scenes/main.tscn").instantiate()
	var p=source.get_node("Player").duplicate();source.free();world.add_child(p)
	var e=load("res://scenes/enemy.tscn").instantiate()
	e.def=root.get_node("Enemies").def_of("boss_fungus");world.add_child(e)
	var h=load("res://scripts/boss_attack.gd").new()
	h.boss=e;h.x=p.position.x;h.warning=0.8;h.kind="parts";world.add_child(h)
	e._stun_timer=3
	h._physics_process(0.4)
	check(h._time==0,"스턴 중 보스 장판 시계 정지")
	e._stun_timer=0;e._eslow_timer=5;e._eslow_factor=0.5
	h._time=0
	h._physics_process(0.4)
	check(is_equal_approx(h._time,0.2),"둔화 중 장판도 같은 비율로 지연")
	e._eslow_timer=0
	h._time=0.8;h._hit=false
	p.health=p.max_health
	var hp:float=p.health
	h._physics_process(0.01)
	check(p.health==hp,"낙하 시작만으로 지상 피해 금지")
	h._time=0.96
	h._physics_process(0.01)
	check(p.health<hp,"낙하 충돌 프레임에서 피해")
	var b=e.boss_controller
	var vp: Vector2 = e.get_viewport_rect().size
	var gy: float = root.get_node("Layout").ground_y()
	b.pattern.attack="charge"; b.pattern.state="warn"
	b._car_transition(vp,gy,p)
	b.pattern.state="attack"; b.pattern.duration=2.0
	b._car_transition(vp,gy,p)
	b.pattern.elapsed=1.0
	b.tick(0)
	e._on_anim_finished()
	check(e.anim.animation in ["drive","attack"] and e.anim.frame==3,"돌진 접촉 프레임 유지")
	b.pattern.state="warn"; b.pattern.attack="reverse"
	b._car_transition(vp,gy,p)
	b.pattern.state="attack"; b.pattern.elapsed=1.0
	b._car_transition(vp,gy,p); b.tick(0)
	check(e.anim.animation in ["reverse","attack"] and e.anim.frame==3 and e.anim.flip_h,"후진은 뒷범퍼가 앞서는 타격 자세")
	world.queue_free();await process_frame
	print("BOSS TIMING ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
