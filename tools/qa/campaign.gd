extends SceneTree
## Continuous campaign: only earned loot, actual shop purchases and unlocked gear.
## Real Touch/attack/item/skill entry points; no health/damage/resource grants.
var results := []
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	var touch = root.get_node("Touch")
	g.new_game()
	g.cheats["skip_events"] = true # Only story/intro is skipped; no combat or resource cheat.
	var active := true
	root.size = Vector2i(1560,720)
	var retries := 0
	for attempt in 60:
		var stage: int = g.frontier_stage()
		g.stage_minor = stage
		g._check_stage_unlocks()
		if g.owns_job("sheriff"):
			g.selected_job = "sheriff"
			g.equipped_grade = g.top_grade("sheriff")
		# Everything below spends actual earnings, never sets inventory/materials/coins.
		if g.pearl_unlocked():
			g.set_blessing("claw")
		for skill in ["warn_shot","shield"]:
			if g.can_buy_skill(skill) and g.coins >= int(g.SKILLS[skill].price)+225: g.buy_skill(skill)
			if g.owns_skill(skill): g.equip_skill("sheriff",skill)
		if g.can_buy_companion("dove") and g.coins >= 525: g.buy_companion("dove")
		if g.can_craft_grade("sheriff") and g.coins >= 1225:g.craft_grade("sheriff")
		# Keep all recipes and gems; sell only surplus through the shop's reserve rule.
		for mid in g.MAT_ORDER:
			var extra: int = maxi(0,g.mat_count(mid)-preload("res://scripts/shop_catalog.gd").reserve_for(mid))
			if extra>0:g.sell_material(mid,extra)
		var reserve := 0 # Survival supplies take priority over saving for a future upgrade.
		var milk_target := 3 if stage>=8 else 0
		while g.inventory["milk"]<milk_target and g.coins>=reserve+g.consumable_price("milk") and g.can_buy_consumable("milk"):
			g.buy_consumable("milk")
		var trap_target := 2 if stage in [10,20] else 0
		while g.inventory["mousetrap"]<trap_target and g.coins>=reserve+g.consumable_price("mousetrap") and g.can_buy_consumable("mousetrap"):
			g.buy_consumable("mousetrap")
		var fire_target := 2 if stage>=8 and stage not in [10,20] else 0
		while g.inventory["firecracker"]<fire_target and g.coins>=reserve+g.consumable_price("firecracker") and g.can_buy_consumable("firecracker"):
			g.buy_consumable("firecracker")
		g.item_slots = ["milk","firecracker","mousetrap"]
		var supplies_before: Dictionary = g.inventory.duplicate()
		var coins_before: int = g.coins
		var world = load("res://scenes/main.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		seed(5100+stage)
		var p = world.get_node("Player")
		for connection in p.died.get_connections():
			p.died.disconnect(connection.callable)
		var cleared := [false]
		world.get_node("Spawner").stage_cleared.connect(func():cleared[0]=true)
		var frames := 0
		while frames < 60*360 and not cleared[0] and not p._dead:
			frames += 1
			var closest: Node2D = null
			var distance := INF
			for e in get_nodes_in_group("enemies"):
				if not e.dead:
					var d := absf(e.position.x-p.position.x)
					if d < distance:
						distance=d; closest=e
			touch.move_axis=0
			touch.crouch_held=false
			touch.melee_held=closest != null and distance<270 and (not closest.is_air() or (active and (not p.on_ground or closest.air_height_now()<170)))
			touch.ranged_held=not touch.melee_held
			if closest != null and closest.boss_controller != null:
				var b = closest.boss_controller
				if closest._id == "boss_snake":
					# React to the new readable body wind-up, not the old car-style warning clock.
					if b.pattern.state=="attack" and b.pattern.attack in ["bite","tail"] and b.pattern.progress()>0.36 and b.pattern.progress()<0.49:
						touch.request_jump()
					elif b.pattern.attack=="dive" and b.pattern.state in ["warn","attack"] and absf(p.position.x-b._target_x)<220:
						touch.move_axis=-1.0 if b._target_x>780 else 1.0
				elif closest._id == "boss_fungus" and b.pattern.state=="attack" and b.pattern.attack in ["charge","brake","reverse"]:
					var bumper:float=closest.position.x-b._car_side*float(b.CAR_CONTACT_X[b.pattern.attack])*closest._sprite_sc
					if absf(bumper-p.position.x)<500 or (b.pattern.attack=="brake" and b.pattern.progress()>0.28 and b.pattern.progress()<0.4):
						touch.request_jump()
				elif b.pattern.state=="warn" and b.pattern.attack in ["charge","bite","tail"]:
					if b.pattern.progress()>0.7:
						touch.request_jump()
				elif b.pattern.state=="attack" and b.pattern.attack in ["charge","bite"] and b.pattern.phase==2:
					if b.pattern.elapsed>1.9:
						touch.request_jump()
				elif b.pattern.attack in ["dive","parts","oil","venom"] and b.pattern.state in ["warn","attack"]:
					touch.move_axis = 1.0 if p.position.x<450 else -1.0
				if b.pattern.state=="warn" and frames%45==0:
					world.get_node("HUD/ItemButton")._use(2)
			elif active and closest != null:
				if closest.position.x<p.position.x-200:
					touch.move_axis=-1
					touch.melee_held=false
					touch.ranged_held=false
				elif closest.is_air():
					if frames%75==0:
						touch.request_jump()
				elif distance>270 and p.position.x<820:
					touch.move_axis=1
					touch.ranged_held=false
					touch.melee_held=false
			elif closest != null and closest._id == "bat" and distance<500 and frames%90<20:
				touch.crouch_held=true
			if p.health < p.max_health-65:
				world.get_node("HUD/ItemButton")._use(0)
			if get_nodes_in_group("enemies").size()>=5 and frames%90==0:
				world.get_node("HUD/ItemButton")._use(1)
			if frames%60==0:
				world.get_node("HUD/SkillButton")._try(0)
				world.get_node("HUD/SkillButton")._try(1)
				world.get_node("HUD/CompanionButton")._try()
			await process_frame
		var row := {"stage":stage,"clear":cleared[0],"seconds":snappedf(frames/60.0,0.1),"hp":snappedf(p.health,0.1),"grade":g.equipped_grade,"job":g.selected_job,"coins_before":coins_before,"coins_after":g.coins,"skills":g.owned_skills.duplicate(),"companion":g.equipped_companion}
		row["supplies_used"]={}
		for id in supplies_before:row["supplies_used"][id]=maxi(0,int(supplies_before[id])-int(g.inventory[id]))
		results.append(row)
		print("COMBAT ",JSON.stringify(row))
		paused=false
		touch.melee_held=false;touch.ranged_held=false;touch.move_axis=0
		world.queue_free()
		await process_frame
		for e in root.get_children():
			if e is AnimatedSprite2D:
				e.queue_free()
		await process_frame
		if cleared[0]:
			if stage==5:g.claim_pearl_intro()
			g.finish_unlock(stage)
			g.advance_stage()
			g.save_game()
			if stage==20:break
		else:
			retries+=1
			if retries>=6:break
	var path := "res://docs/reports/act1-campaign.json"
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"\t"));file.close()
	var won: bool = g.act1_complete()
	print("CAMPAIGN ","OK" if won else "FAIL"," clears=",g.cleared_stages.size()," attempts=",results.size()," retries=",retries," coins=",g.coins)
	await preload("res://tools/qa/finish.gd").finish(self,0 if won else 1)
