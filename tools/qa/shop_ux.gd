extends SceneTree
const Catalog := preload("res://scripts/shop_catalog.gd")
var failures := 0
var shop: Control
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
	g.sandbox = true
	g.coins = 10000
	g.owned_grades = {"base":[1],"sheriff":[1],"maid":[],"jazz":[]}
	g.unlocked_jobs = ["base","sheriff","maid","jazz"]
	g.selected_job = "sheriff"
	g.stage_minor = 7
	g.shop_focus = "item"
	shop = load("res://scenes/shop.tscn").instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	check(shop._tab == "item" and g.shop_focus == "", "shop consumes navigation focus")
	check(shop._rows.size() == g.CONSUMABLES.size(), "all seven consumables listed")
	shop._select("item:mousetrap")
	check(shop._primary.disabled, "trap stage gate disables purchase")
	check(Catalog.entry("item","mousetrap").gate.contains("1-9"), "trap gate explanation")
	shop._select("item:milk")
	shop._quantity = 5
	shop._draw_detail()
	var before: int = g.coins
	shop._primary.pressed.emit()
	check(g.inventory.milk == 5 and g.coins == before-5*g.consumable_price("milk"), "quantity five exact payment")
	g.item_slots = ["","",""]
	shop._draw_detail()
	check(shop._item_equip != null and shop._item_equip.text == "소지품에 장착", "purchased item offers direct equip")
	shop._item_equip.pressed.emit()
	check(g.item_slots == ["milk","",""] and shop._item_equip.disabled, "item equips into empty slot and disables already slotted action")
	g.item_slots = ["bomb","pepper","mousetrap"]
	shop._draw_detail()
	check(shop._item_equip.text == "첫 소지품과 교체", "full item slots explain replacement")
	shop._item_equip.pressed.emit()
	check(g.item_slots == ["milk","pepper","mousetrap"], "full item slots replace only first slot")
	shop._equip_item("milk")
	check(g.item_slots == ["milk","pepper","mousetrap"] and g.inventory.milk == 5, "item equip cannot duplicate or consume inventory")
	g.coins = 4*g.consumable_price("milk")
	shop._draw_detail()
	check(shop._primary.disabled, "quantity five unaffordable at four prices")
	before = g.coins
	shop._act()
	check(g.coins == before and g.inventory.milk == 5, "disabled quantity purchase is atomic")
	g.coins = 10000
	g.stage_minor = 20
	shop._set_tab("skill")
	shop._select("skill:sweep")
	check(shop._primary.disabled and Catalog.entry("skill","sweep").gate.contains("먼저 제작"), "unowned job skill explains locked ownership")
	shop._select("skill:warn_shot")
	shop._primary.pressed.emit()
	check(g.owns_skill("warn_shot") and shop._primary.text == "바로 장착", "buy changes same-screen action to equip")
	shop._primary.pressed.emit()
	check(g.is_equipped("sheriff","warn_shot"), "skill direct equip")
	g.buy_skill("shield")
	g.equip_skill("sheriff","shield")
	g.buy_skill("support")
	shop._select("skill:support")
	check(shop._primary.text == "첫 슬롯과 교체", "full slots explain replacement")
	shop._primary.pressed.emit()
	check(g.is_equipped("sheriff","support") and g.equipped_for("sheriff").size() == 2, "full slot replace respects cap")
	shop._set_tab("suggest")
	shop._select("companion:dove")
	# Recommendation stays selected after purchase so direct equip remains available.
	shop._primary.pressed.emit()
	check(g.owns_companion("dove") and shop._row().id == "dove", "recommendation purchase retains detail")
	g.owned_companions = []
	g.equipped_companion = ""
	shop._set_tab("companion")
	shop._select("companion:dove")
	shop._primary.pressed.emit()
	check(g.owns_companion("dove"), "companion purchase")
	g.equip_companion("")
	shop._refresh()
	shop._primary.pressed.emit()
	check(g.equipped_companion == "dove", "companion direct equip")
	for mid in ["fur_gray","sack","cheese_crumb"]: g.materials[mid] = 100
	shop._set_tab("craft")
	shop._select("craft:maid")
	shop._primary.pressed.emit()
	check(g.owns_job("maid") and g.mat_count("sack") == 98, "craft consumes actual recipe")
	shop._primary.pressed.emit()
	check(g.selected_job == "maid" and g.equipped_grade == 1, "crafted job direct equip")
	for mid in g.grade_mats("maid"): g.materials[mid] = 100
	shop._set_tab("grade")
	shop._select("grade:maid")
	shop._primary.pressed.emit()
	check(g.top_grade("maid") == 2 and not g.owned_grades.maid.has(1), "grade synthesis consumes previous grade")
	g.materials.fur_gray = 100
	g.materials.gem_gravel = 3
	shop._set_tab("sell")
	shop._select("sell:fur_gray")
	var protected: int = Catalog.reserve_for("fur_gray")
	shop._primary.pressed.emit()
	check(g.mat_count("fur_gray") == protected, "safe sale retains crafting reserves")
	shop._select("sell:gem_gravel")
	check(shop._primary.disabled, "safe sale protects all gems")
	shop._request_sell_all()
	check(g.mat_count("gem_gravel") == 3 and shop._confirm.visible, "sell-all requires local confirmation")
	shop._confirm.hide()
	shop._confirm_sell()
	check(g.mat_count("gem_gravel") == 0, "confirmed sale includes gems")
	var capture := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--capture": capture = true
	if capture:
		g.materials.fur_gray = 4
		g.coins = 420
		for dims in [Vector2i(1560,720),Vector2i(1280,800)]:
			root.size = dims
			for tab in ["item","craft","sell"]:
				shop._set_tab(tab)
				if tab == "item": shop._select("item:milk")
				for i in 5: await process_frame
				await RenderingServer.frame_post_draw
				var path := "res://docs/reports/act1-shots/shop_finish_%s_%dx%d.png" % [tab,dims.x,dims.y]
				root.get_texture().get_image().save_png(path)
				check(shop._body.get_global_rect().end.y <= root.get_visible_rect().end.y, "body within viewport")
				check(shop._primary.get_global_rect().end.y <= shop._body.get_global_rect().end.y, "primary action pinned within panel")
				for button in shop._tab_btns.values():
					check(button.get_global_rect().end.x <= root.get_visible_rect().end.x, "tabs within viewport")
	print("SHOP UX ", "OK" if failures == 0 else "FAIL", " failures=",failures)
	# Stop automatic scene tracking before the cleanup frame can start menu music.
	root.get_node("Music").set_process(false)
	current_scene = null
	shop.queue_free()
	await process_frame
	await load("res://tools/qa/finish.gd").finish(self, failures)
