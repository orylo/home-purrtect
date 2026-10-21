extends SceneTree
const Art=preload("res://scripts/act1_art.gd")
var ids=["fungus_car","snake","dove","chihuahua","pearl","max"]
var actors: Array=[]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size=Vector2i(1280,800)
	root.content_scale_size=Vector2i(1280,800)
	var scene=Node2D.new();root.add_child(scene);current_scene=scene
	var bg=ColorRect.new();bg.color=Color("e6d2a6");bg.size=Vector2(1280,800);scene.add_child(bg)
	for i in ids.size():
		var pos=Vector2(210+(i%3)*420,350+(i/3)*375)
		var actor=Art.actor(ids[i],250,"idle")
		actor.position=pos;scene.add_child(actor);actors.append(actor)
		var label=Label.new();label.text=ids[i];label.position=pos-Vector2(170,300);label.add_theme_font_override("font",load("res://assets/fonts/SBAggro-Medium.ttf"));label.add_theme_color_override("font_color",Color("332d25"));label.add_theme_font_size_override("font_size",24);scene.add_child(label)
	var dir="res://build/animation-preview"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in 96:
		for i in ids.size():
			var a: AnimatedSprite2D=actors[i]
			var group=mini(f/24,3)
			var anims=["idle","walk","attack","shoot"] if i<2 else (["fly","fly","fly","fly"] if i==2 else (["run","run","run","run"] if i==3 else ["idle","talk","gesture","idle"]))
			var anim: String=anims[group]
			a.animation=anim
			a.frame=int(f%24/float(24)*a.sprite_frames.get_frame_count(anim))
			a.pause()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir+"/%03d.png"%f)
	print("ANIMATION PREVIEW OK")
	await preload("res://tools/qa/finish.gd").finish(self)
