extends SceneTree
const Content=preload("res://scripts/unlock_content.gd")
const OUT="res://docs/reports/unlock-audit-2026-10-23/"
var observations:=[]
var capture:=false
func _initialize()->void:call_deferred("run")
func clean()->void:
	paused=false
	if current_scene!=null:current_scene.queue_free();current_scene=null
	await process_frame
func run()->void:
	if not "--smoke" in OS.get_cmdline_user_args():quit(1);return
	capture="--capture" in OS.get_cmdline_user_args()
	root.size=Vector2i(1560,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var g=root.get_node("GameState")
	for stage in ([] if "--story-only" in OS.get_cmdline_user_args() else [15,17,19]):
		g.reset_progress();g.mode="player";g.stage_minor=stage;g.cheats["skip_events"]=true
		for n in range(1,stage):g.cleared_stages.append(n)
		g.award_stage_clear(1);g._check_stage_unlocks()
		change_scene_to_file("res://scenes/main.tscn")
		for f in 4:await process_frame
		var hud=current_scene.get_node("HUD")
		hud.show_clear()
		var row={"stage":stage,"result_button":hud.clear_next.text,"pending_before":g.pending_unlock_stage()}
		if capture:await snap("result_%d"%stage)
		hud._on_clear_next()
		for f in 4:await process_frame
		row["actual_destination"]=current_scene.scene_file_path
		row["pending_after_next"]=g.pending_unlock_stage()
		var next_unlock:int=16 if stage==15 else (19 if stage==17 else 20)
		for n in range(stage+1,next_unlock+1):
			g.stage_minor=n;g.award_stage_clear(1)
		row["pending_after_next_unlock"]=g.pending_unlock_stage()
		row["original_event_seen"]=g.unlock_seen.has(stage)
		observations.append(row);print("AUDIT ROUTE ",JSON.stringify(row))
		await clean()
	for stage in ([] if "--story-only" in OS.get_cmdline_user_args() else g.UNLOCK_STAGES):
		g.reset_progress();g.mode="player";g.stage_minor=stage+1;g.coins=1000
		for n in range(1,stage+1):g.cleared_stages.append(n)
		g._check_stage_unlocks();g.unlock_seen=[stage];g.pending_event_stage=stage
		g.owned_grades={"base":[1],"sheriff":[1],"maid":[1]};g.selected_job="maid"
		g.owned_companions=["dove"];g.equipped_companion="dove"
		change_scene_to_file("res://scenes/event.tscn")
		for f in 4:await process_frame
		if capture:await snap("offer_%d"%stage)
		if stage in [9,13,15,16,17,19]:
			current_scene._open(Content.offer(stage))
			for f in 4:await process_frame
			var row={"stage":stage,"action":Content.offer(stage).action,"equipped_job":g.selected_job,"shop_tab":current_scene._tab,"selected_item":current_scene._selected}
			observations.append(row);print("AUDIT FOCUS ",JSON.stringify(row))
			if capture:await snap("destination_%d"%stage)
		await clean()
	if capture:
		for stage in [3,5,7,9,13,15,16,17,19,20]:
			var index:int={3:1,5:2,7:4,9:2,13:0,15:0,16:0,17:1,19:1,20:1}[stage]
			var world=Node.new();root.add_child(world);current_scene=world
			var story=load("res://scripts/story_player.gd").new();world.add_child(story)
			story.call_deferred("play",[Content.pages(stage)[index]])
			for f in 900:await process_frame
			await snap("story_%d"%stage)
			for b in buttons(story):
				if b.text=="건너뛰기":b.pressed.emit()
			for f in 4:await process_frame
			await clean()
	if not observations.is_empty():
		var file=FileAccess.open(OUT+"observations.json",FileAccess.WRITE);file.store_string(JSON.stringify(observations,"\t"));file.close()
	print("UNLOCK AUDIT PROBE COMPLETE observations=",observations.size())
	await preload("res://tools/qa/finish.gd").finish(self,0)
func snap(name:String)->void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")
func buttons(n:Node)->Array:
	var out:=[]
	if n is Button and n.is_visible_in_tree():out.append(n)
	for c in n.get_children():out.append_array(buttons(c))
	return out
