extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for id in ["fungus_car","snake","dove","chihuahua","pearl","max"]:
		var sf: SpriteFrames=load("res://assets/act1/%s/%s_frames.tres" % [id,id])
		var anims=["idle","walk","attack","shoot"] if id in ["fungus_car","snake"] else (["fly"] if id=="dove" else (["run"] if id=="chihuahua" else ["idle","talk","gesture"]))
		if id=="fungus_car":anims += ["drive","brake","reverse","breakdown"]
		if id=="snake":anims += ["slither","tail","dive"]
		for anim in anims:
			check(sf.has_animation(anim),id+" has "+anim)
			if not sf.has_animation(anim):continue
			var unique: Dictionary={}
			for i in sf.get_frame_count(anim):
				var tex=sf.get_frame_texture(anim,i)
				unique[tex.resource_path]=true
			check(unique.size()>= (8 if id in ["dove","chihuahua"] else (5 if id=="max" and anim=="gesture" else 6)),id+" "+anim+" distinct continuous frames")
	var figure=load("res://scripts/npc_figure.gd").new()
	figure.character="pearl";root.add_child(figure)
	figure.set_fig(Color.WHITE,"shy");figure.speak();figure._process(0.2)
	check(figure._texture==load("res://assets/act1/pearl/3.png"),"animated NPC must retain requested shy expression")
	figure.queue_free()
	var g=root.get_node("GameState");g.reset_progress();g.mode="dev"
	var world=Node2D.new();root.add_child(world)
	var source=load("res://scenes/main.tscn").instantiate()
	var player=source.get_node("Player").duplicate();source.free();world.add_child(player)
	var e=load("res://scenes/enemy.tscn").instantiate()
	e.def=root.get_node("Enemies").def_of("boss_fungus");world.add_child(e)
	var b=e.boss_controller
	b.pattern.state="attack";b.pattern.attack="charge";b.pattern.phase=2;b.pattern.duration=3.2
	b.pattern.elapsed=0.8;b.tick(0)
	var f=e.anim.frame
	b.pattern.elapsed=1.2;b.tick(0)
	check(e.anim.frame!=f,"charge draws successive frames instead of holding one pose")
	b.pattern.attack="nuts";b.pattern.duration=2.4;b.pattern.phase=1;b.pattern.elapsed=0;b._fired=0
	b.tick(0)
	b.pattern.elapsed=b.pattern.duration*float(b.RELEASE_FRAME-1)/24.0+0.0001;b.tick(0)
	check(get_nodes_in_group("boss_shots").is_empty(),"nut cannot fire before muzzle-flash measured flash frame")
	b.pattern.elapsed=b.pattern.duration*float(b.RELEASE_FRAME)/24.0+0.0001;b.tick(0)
	check(get_nodes_in_group("boss_shots").size()==1,"nut fires at muzzle-flash measured flash frame")
	b.tick(0)
	check(get_nodes_in_group("boss_shots").size()==1,"one release per shot")
	e.apply_stun(1);b.tick(0.01)
	check(not e.anim.is_playing(),"stunned boss stops animation too")
	world.queue_free();await process_frame
	print("ANIMATION ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
