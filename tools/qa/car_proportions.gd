extends SceneTree
var failures:=0
var design:Node
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	design=root.get_node("Design")
	root.size=Vector2i(1560,1080)
	var g=root.get_node("GameState");g.reset_progress();g.mode="dev";g.sandbox=true
	var world=Node2D.new();root.add_child(world);current_scene=world
	var source=load("res://scenes/main.tscn").instantiate()
	var hero=source.get_node("Player").duplicate();source.free();world.add_child(hero);hero.set_physics_process(false)
	var e=load("res://scenes/enemy.tscn").instantiate();e.def=root.get_node("Enemies").def_of("boss_fungus");world.add_child(e);e.set_physics_process(false)
	var sc:float=e._sprite_sc
	var standing=load("res://assets/sprites/fungus/idle/idle_00.png")
	var standing_sc:=280.0/float(standing.get_height())
	# Hand-measured head bounds: standing y30..145; new idle y215..291.
	check(absf(sc-(390.0/512.0*1.7*0.85))<0.001,"approved 85% vehicle scale applied to full character")
	check(e.anim.sprite_frames.get_frame_texture("idle",0).get_width()==768,"wide vehicle canvas")
	check(hero.z_index>e.z_index,"large car cannot hide Cheese")
	var shape=e.get_node("Hitbox/CollisionShape2D")
	check(shape.position==Vector2.ZERO,"legacy child offset removed from new body hitbox")
	var center:Vector2=e.get_node("Hitbox").position
	check(absf(center.y+100.0*sc)<0.1,"hitbox sits inside leather body")
	check(is_equal_approx(shape.shape.size.x,520.0*sc),"wide shoe hitbox covers actual body")
	hero.queue_free();e.queue_free();await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		var bg=ColorRect.new();bg.color=design.PAPER;bg.size=Vector2(1560,1080);world.add_child(bg)
		add_label(world,"스탠딩 기준 · 선택한 신발차85%",Vector2(40,20))
		add_label(world,"이전 차 · 큰 운전자",Vector2(540,80))
		add_label(world,"선택한 차 · 전체85%",Vector2(540,565))
		for gy in [490.0,1000.0]:
			var st=Sprite2D.new();st.texture=standing;st.scale=Vector2.ONE*standing_sc;st.position=Vector2(200,gy-float(standing.get_height())*standing_sc*.5);world.add_child(st)
			add_label(world,"기존 스탠딩",Vector2(100,gy+16))
		var old=Sprite2D.new();old.texture=load("res://assets/act1/fungus_car/animation/0.png");old.scale=Vector2.ONE*(390.0/512.0*1.5);old.position=Vector2(900,490-224.0*old.scale.x);world.add_child(old)
		var fresh=Sprite2D.new();fresh.texture=load("res://assets/act1/fungus_car/animation-v4/24.png");fresh.scale=Vector2.ONE*sc;fresh.position=Vector2(900,1000-224.0*sc);world.add_child(fresh)
		add_label(world,"선택 크기 머리 약84px · 스탠딩 약102px",Vector2(520,1030))
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/reports/act1-shots/car_v4_proportions.png")
	world.queue_free();await process_frame
	print("CAR PROPORTIONS ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
func add_label(parent:Node,text:String,pos:Vector2)->void:
	var l=design.label(text,"body",design.INK);l.position=pos;parent.add_child(l)
