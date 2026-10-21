extends RefCounted
## Shop presentation derives prices, ownership and recipes from _state().
const ITEM_ICONS := {"bandage":"food/medkit", "milk":"food/milk", "anchovy":"food/fish", "firecracker":"gadgets/firecracker", "bomb":"gadgets/bomb", "pepper":"gadgets/pepper_shaker", "mousetrap":"gadgets/mousetrap"}
const JOBS := ["sheriff", "maid", "jazz"]

static func _state():
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")

static func passed(stage: int) -> bool:
	return _state().stage_minor > stage or _state().cleared_stages.has(stage)

static func entries(tab: String) -> Array:
	var out: Array = []
	if tab == "suggest":
		for category in ["craft", "grade", "skill", "companion", "item"]:
			for row in entries(category):
				if row.ready and not row.owned:
					out.append(row)
		if out.is_empty():
			out = entries("craft") + entries("skill") + entries("item")
		return out
	var ids: Array = []
	match tab:
		"item": ids = _state().CONSUMABLES.keys()
		"skill": ids = _state().SKILLS.keys()
		"companion": ids = _state().COMPANION_ORDER.duplicate()
		"craft": ids = _state().CRAFT_RECIPES.keys()
		"grade": ids = JOBS.duplicate()
		"sell": ids = _state().MAT_ORDER.duplicate()
	for id in ids:
		if tab == "sell" and _state().mat_count(id) == 0:
			continue
		out.append(entry(tab, id))
	return out

static func reserve_for(id: String) -> int:
	if id.begins_with("gem_"):
		return _state().mat_count(id) # Pearl's gifts are never sold by the safe action.
	var reserve := 0
	for job in _state().CRAFT_RECIPES:
		if not _state().owns_job(job):
			reserve += int(_state().CRAFT_RECIPES[job].mats.get(id, 0))
	for job in JOBS:
		# Retain the Act 1 synthesis recipe even before its base job is crafted.
		if _state().top_grade(job) < 2:
			reserve += int(_state().GRADE_CRAFT.get(job, {}).get(2, {}).get(id, 0))
	return reserve

static func requirements(mats: Dictionary, price: int) -> String:
	var lines: Array[String] = ["코인 %d / %d%s" % [_state().coins, price, "  ·  %d 부족" % (price - _state().coins) if _state().coins < price else "  ·  충분"]]
	for mid in mats:
		var have: int = _state().mat_count(mid)
		var need: int = int(mats[mid])
		lines.append("%s %d / %d%s" % [_state().MATERIALS[mid].name, have, need, "  ·  %d 부족" % (need-have) if have < need else "  ·  충분"])
	return "\n".join(lines)

static func entry(kind: String, id: String) -> Dictionary:
	var row := {"kind":kind, "id":id, "name":"", "desc":"", "price":0, "owned":false, "count":0, "ready":false, "gate":"", "requirements":"", "action":"", "equipped":false, "icon":"", "job":""}
	var d: Dictionary = {}
	match kind:
		"item":
			d = _state().CONSUMABLES[id]
			row.price = _state().consumable_price(id)
			row.count = int(_state().inventory.get(id, 0))
			row.ready = _state().can_buy_consumable(id)
			row.action = "구매"
			row.icon = "res://assets/items/%s.png" % ITEM_ICONS[id]
			var gate: int = int(_state().CONSUMABLE_UNLOCK_STAGES.get(id, 0))
			if gate > 0 and not passed(gate): row.gate = "1-%d 클리어 후 구매" % gate
		"skill":
			d = _state().SKILLS[id]
			row.job = String(d.job)
			row.price = int(d.price)
			row.owned = _state().owns_skill(id)
			row.equipped = _state().is_equipped(d.job, id)
			row.ready = _state().can_buy_skill(id)
			row.action = "스킬 구매"
			row.desc = "%s 전용 · 재사용 %d초\n%s" % [_state().job_title(d.job, 1), int(d.cd), d.desc]
			if not _state().owns_job(d.job): row.gate = "직업을 먼저 제작하세요"
			var gate: int = _state().SKILL_UNLOCK_STAGES[int(d.order)-1]
			if not passed(gate): row.gate += ("\n" if row.gate != "" else "") + "1-%d 클리어 후 구매" % gate
		"companion":
			d = _state().COMPANIONS[id]
			row.price = int(d.price)
			row.owned = _state().owns_companion(id)
			row.equipped = _state().equipped_companion == id
			row.ready = _state().can_buy_companion(id)
			row.action = "호루라기 구매"
			row.icon = "res://assets/act1/%s/0.png" % id
			if not passed(d.meet): row.gate = "1-%d에서 구출 후 구매" % int(d.meet)
		"craft":
			d = _state().CRAFT_RECIPES[id]
			row.job = id
			row.price = int(d.coin)
			row.owned = _state().owns_job(id)
			row.equipped = _state().selected_job == id
			row.ready = _state().can_craft_job(id)
			row.action = "직업 제작"
			row.desc = "이름없는 등급의 직업 장비를 만듭니다.\n제작 뒤 여기서 바로 장착할 수 있어요."
			row.requirements = requirements(d.mats, row.price)
			if not _state().is_job_unlocked(id): row.gate = "맥스의 상점 개방 후 제작"
		"grade":
			row.job = id
			var next: int = _state().next_grade(id)
			row.name = _state().job_title(id, maxi(1, next))
			row.price = _state().craft_grade_cost(id)
			row.count = _state().top_grade(id)
			row.ready = _state().can_craft_grade(id)
			row.action = "등급 합성"
			row.desc = "직전 등급 장비 1개를 소모합니다.\n재료와 코인을 합쳐 다음 등급 장비를 만듭니다."
			row.requirements = requirements(_state().grade_mats(id), row.price)
			if not _state().owns_job(id): row.gate = "직업 장비를 먼저 얻으세요"
			elif next == 0: row.gate = "최고 등급 보유"
			elif _state().stage_major == 1:
				if next > 2: row.gate = "다음 등급은 2막에서 합성"
				elif not passed(_state().GRADE_UNLOCK_STAGE): row.gate = "1-%d 클리어 후 합성" % _state().GRADE_UNLOCK_STAGE
			if row.count > 0 and (next == 0 or (_state().stage_major == 1 and next > 2)):
				row.owned = true
				row.name = _state().job_title(id,row.count)
				row.equipped = _state().selected_job == id and _state().equipped_grade == row.count
				row.desc = "보유 중인 최고 등급 장비입니다."
		"sell":
			d = _state().MATERIALS[id]
			row.price = int(d.sell)
			row.count = _state().mat_count(id)
			row.ready = row.count > reserve_for(id)
			row.action = "여유분 판매"
			row.desc = "개당 %d코인\n제작·합성에 필요한 재료와 펄에게 줄 보석은 남깁니다." % row.price
			row.requirements = "보유 %d개 · 보호 %d개 · 판매 가능 %d개" % [row.count, mini(row.count, reserve_for(id)), maxi(0, row.count - reserve_for(id))]
			row.icon = "res://assets/items/loot/%s.png" % id
	if row.name == "": row.name = String(d.get("name", id))
	if row.desc == "": row.desc = String(d.get("desc", ""))
	if row.requirements == "" and kind != "sell": row.requirements = requirements({}, row.price)
	return row
