extends SceneTree
const Art=preload("res://scripts/act1_art.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	if not "--smoke" in OS.get_cmdline_user_args():quit(1);return
	root.size=Vector2i(1560,720)
	var sf:SpriteFrames=load("res://assets/act1/pearl/pearl_frames.tres")
	for anim in ["idle","talk","gesture","seated"]:
		check(sf.get_frame_count(anim)==6,anim+" six frames")
	for mood in ["happy","annoyed","shy","bless","laugh"]:
		check(sf.has_animation(mood),mood+" retained")
	var g=root.get_node("GameState");g.reset_progress();g.mode="player";g.cleared_stages=[1,2,3,4,5];g.coachmark_seen=["prep","pearl","max","skill","dove"];g.pearl_favor=120
	change_scene_to_file("res://scenes/pearl.tscn")
	for f in 12:await process_frame
	check(current_scene._figure.mood=="seated","high favor retains shy personality in window scene")
	check(current_scene._figure._texture.resource_path.contains("/window/"),"window uses dedicated upper-body texture")
	var figure=current_scene._figure
	check(figure.get_script().resource_path.ends_with("pearl_window.gd"),"outside dialogue uses dedicated spatial window scene")
	for expression in ["neutral","happy","annoyed","shy","bless","laugh","seated"]:
		figure.set_fig(Color.WHITE,expression);figure._process(2.0)
		check(figure._texture!=null and figure._texture.resource_path.contains("/window/"),"window supports "+expression)
	figure.set_fig(Color.WHITE,"neutral");figure.speak();figure._process(0.01)
	var first=figure._texture
	figure._process(0.15)
	check(first!=figure._texture,"window speech advances dedicated mouth frames")
	current_scene._menu()
	if "--capture" in OS.get_cmdline_user_args():
		var out="res://docs/reports/pearl-window";DirAccess.make_dir_recursive_absolute(out)
		await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(out+"/conversation.png")
		g.pearl_favor=0;current_scene._menu()
		for f in 12:await process_frame
		await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(out+"/standing.png")
		change_scene_to_file("res://scenes/home.tscn")
		for f in 12:await process_frame
		await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png(out+"/home.png")
	print("PEARL REDESIGN ","OK" if failures==0 else "FAIL")
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
