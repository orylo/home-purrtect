extends SceneTree
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=root.get_node("GameState")
	g.reset_progress()
	check(g.has_method("pending_unlock_stage"),"persistent unlock event contract exists")
	if g.has_method("pending_unlock_stage"):
		for stage in [3,5,7,9,10,13,15,16,17,19,20]:
			g.reset_progress();g.stage_minor=stage
			g.award_stage_clear(1)
			check(g.pending_unlock_stage()==stage,"queue unlock %d"%stage)
			var coins:int=g.coins
			g.save_game();g.reset_progress();g.load_game()
			check(g.pending_unlock_stage()==stage,"interrupted unlock restore %d"%stage)
			g.finish_unlock(stage)
			check(g.pending_unlock_stage()==0,"finished unlock clears pending")
			g.award_stage_clear(1)
			check(g.pending_unlock_stage()==0 and g.coins==coins,"replay no repeat reward or event")
			g.save_game();g.reset_progress();g.load_game()
			check(g.pending_unlock_stage()==0,"seen event persists")
	g.reset_progress();g.stage_minor=10;g._check_stage_unlocks();g.coins=9999
	check(not g.can_buy_skill("sweep"),"unowned profession skill cannot be purchased")
	print("UNLOCKS ","OK" if failures==0 else "FAIL"," failures=",failures)
	await preload("res://tools/qa/finish.gd").finish(self,0 if failures==0 else 1)
