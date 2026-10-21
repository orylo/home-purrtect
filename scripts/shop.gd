extends Control
## A single purchase decision at a time; the catalogue owns all displayed state.
const Catalog := preload("res://scripts/shop_catalog.gd")
const Art := preload("res://scripts/act1_art.gd")
const TABS := [["suggest","추천"],["item","소모품"],["skill","스킬"],["companion","동료"],["craft","직업 제작"],["grade","등급 합성"],["sell","전리품"]]
var _tab := "suggest"
var _tab_btns := {}
var _rows: Array = []
var _selected := ""
var _quantity := 1
var _list: VBoxContainer
var _details: VBoxContainer
var _actions: VBoxContainer
var _coin_lbl: Label
var _equipment: Label
var _toast: Label
var _primary: Button
var _item_equip: Button
var _confirm: ConfirmationDialog
var _pending_sell := ""
var _body: HBoxContainer

func _ready() -> void:
	_build()
	var focus: String = GameState.shop_focus
	GameState.shop_focus = ""
	_set_tab(focus if focus != "" else "suggest")

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Design.CANVAS
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge, Design.EDGE)
	add_child(margin)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", Design.GAP)
	margin.add_child(root_box)
	var header := HBoxContainer.new()
	root_box.add_child(header)
	header.add_theme_constant_override("separation", Design.GAP)
	var merchant := TextureRect.new()
	merchant.texture = Art.portrait("max")
	merchant.custom_minimum_size = Vector2(64,48)
	merchant.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	merchant.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(merchant)
	var title := Design.label("맥스의 잡화점", "display_s", Design.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_coin_lbl = Design.label("", "title", Design.CHEESE)
	header.add_child(_coin_lbl)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", Design.GAP_XS)
	root_box.add_child(tabs)
	for pair in TABS:
		var b := Design.button(pair[1], "paper", Design.FS_BODY)
		b.custom_minimum_size.y = Design.BTN_MIN_H
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(pair[0]))
		tabs.add_child(b)
		_tab_btns[pair[0]] = b
	_equipment = Design.label("", "caption", Design.PAPER)
	root_box.add_child(_equipment)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", Design.GAP)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(_body)
	var list_panel := PanelContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_stretch_ratio = 0.9
	list_panel.add_theme_stylebox_override("panel", Design.panel_box(Design.PAPER_DEEP))
	_body.add_child(list_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list_margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: list_margin.add_theme_constant_override("margin_"+edge, Design.GAP_XS)
	list_panel.add_child(list_margin)
	list_margin.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", Design.GAP_XS)
	scroll.add_child(_list)
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.1
	detail_panel.add_theme_stylebox_override("panel", Design.panel_box(Design.PAPER))
	_body.add_child(detail_panel)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var detail_margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: detail_margin.add_theme_constant_override("margin_"+edge, Design.GAP_LG)
	detail_panel.add_child(detail_margin)
	var detail_layout := VBoxContainer.new()
	detail_layout.add_theme_constant_override("separation", Design.GAP)
	detail_margin.add_child(detail_layout)
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_layout.add_child(detail_scroll)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", Design.GAP_XS)
	detail_layout.add_child(_actions)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", Design.GAP_XS)
	detail_scroll.add_child(_details)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", Design.GAP)
	root_box.add_child(footer)
	var home := Design.button("← 홈", "paper", Design.FS_BODY)
	home.custom_minimum_size = Vector2(160, Design.BTN_MIN_H)
	home.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/home.tscn"))
	footer.add_child(home)
	_toast = Design.label("맥스 : 필요한 걸 골라 봐. 재료는 아껴두라고!", "body", Design.PAPER)
	_toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_toast)
	var prep := Design.button("전투 준비 →", "paper", Design.FS_BODY)
	prep.custom_minimum_size = Vector2(208, Design.BTN_MIN_H)
	prep.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/select.tscn"))
	footer.add_child(prep)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "보호한 재료도 판매할까요?"
	_confirm.ok_button_text = "전량 판매"
	_confirm.cancel_button_text = "남겨두기"
	_confirm.confirmed.connect(_confirm_sell)
	add_child(_confirm)

func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _set_tab(tab: String) -> void:
	_tab = "grade" if tab == "level" else tab
	if not _tab_btns.has(_tab): _tab = "suggest"
	_selected = ""
	_quantity = 1
	_refresh()

func _refresh() -> void:
	_coin_lbl.text = "%s 코인" % String.num_int64(GameState.coins)
	var companion: String = GameState.COMPANIONS.get(GameState.equipped_companion, {}).get("name", "없음")
	_equipment.text = "현재 장착  ·  %s  ·  동료 %s  ·  스킬 %d/%d" % [GameState.job_title(GameState.selected_job, GameState.equipped_grade), companion, GameState.equipped_for(GameState.selected_job).size(), GameState.skill_slots()]
	for id in _tab_btns: Design.style_button(_tab_btns[id], "cheese" if id == _tab else "paper", Design.FS_BODY)
	_rows = Catalog.entries(_tab)
	var selection_exists := false
	for row in _rows:
		if row.kind + ":" + row.id == _selected: selection_exists = true
	if not selection_exists and _tab == "suggest" and _selected.contains(":"):
		var parts := _selected.split(":")
		_rows.push_front(Catalog.entry(parts[0],parts[1]))
	elif not selection_exists:
		_selected = ""
	_clear(_list)
	for row in _rows:
		var key: String = row.kind + ":" + row.id
		if _selected == "": _selected = key
		var state: String = "장착 중" if row.equipped else ("보유" if row.owned else ("구매 가능" if row.ready else "조건 확인"))
		if row.kind == "item": state = "보유 %d개 · %d코인" % [row.count, row.price]
		elif row.kind == "sell": state = "보유 %d개 · 여유 %d개" % [row.count, maxi(0,row.count-Catalog.reserve_for(row.id))]
		elif row.kind == "grade": state = "보유 %s" % (GameState.rank_label(row.count,row.id) if row.count > 0 else "없음")
		var b := Design.button(row.name + "\n" + state, "paper", Design.FS_BODY)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = Design.CARD_H
		b.clip_text = true
		b.pressed.connect(_select.bind(key))
		if key == _selected: Design.style_button(b,"cheese",Design.FS_BODY)
		_list.add_child(b)
	if _rows.is_empty():
		var empty := Design.label("아직 팔 전리품이 없어요.\n전투에서 모은 물건을 가져오세요.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
	_draw_detail()

func _select(key: String) -> void:
	_selected = key
	_quantity = 1
	_refresh()

func _line(text: String, kind: String = "body", color: Color = Design.INK) -> Label:
	var label := Design.label(text,kind,color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("outline_size", 0)
	_details.add_child(label)
	return label

func _row() -> Dictionary:
	for row in _rows:
		if row.kind + ":" + row.id == _selected: return row
	return {}

func _draw_detail() -> void:
	_clear(_details)
	_clear(_actions)
	_primary = null
	_item_equip = null
	var row := _row()
	if row.is_empty():
		_line("다음 전투에서 만나요!", "title")
		return
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", Design.GAP)
	_details.add_child(heading)
	var title := _line(row.name, "title")
	title.reparent(heading)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(72,72)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if row.icon != "" and ResourceLoader.exists(row.icon): icon.texture = load(row.icon)
	elif row.job != "":
		var path: String = "res://assets/sprites/cheese/%s/cheese_%s.tres" % [row.job,row.job]
		if ResourceLoader.exists(path):
			var frames: SpriteFrames = load(path)
			if frames.has_animation("idle"): icon.texture = frames.get_frame_texture("idle",0)
	if icon.texture != null: heading.add_child(icon)
	else: icon.free()
	_line(row.desc)
	if row.kind == "item":
		_line("보유 %d개 · 전투에는 종류마다 최대 5개 사용" % row.count, "caption")
		var amounts := HBoxContainer.new()
		_details.add_child(amounts)
		for n in [1,5]:
			var b := Design.button("%d개" % n,"paper",Design.FS_BODY)
			b.custom_minimum_size = Vector2(120,Design.BTN_MIN_H)
			b.pressed.connect(func(): _quantity = n; _draw_detail())
			Design.style_button(b,"cheese" if _quantity == n else "paper",Design.FS_BODY)
			amounts.add_child(b)
		_line(Catalog.requirements({}, row.price * _quantity),"caption")
	elif row.owned:
		_line("보유 중 · 구매 비용을 다시 내지 않아요", "caption")
	else: _line(row.requirements,"caption")
	if row.gate != "" and (not row.owned or row.kind == "grade"): _line(row.gate,"body",Design.RED)
	if row.kind == "grade" and row.count > 0 and GameState.next_grade(row.id) > 0:
		_line("소모 장비: %s 1개" % GameState.job_title(row.id,row.count),"caption",Design.RED)
	_primary = Design.button("", "cheese", Design.FS_BODY)
	_primary.custom_minimum_size.y = Design.BTN_MIN_H
	_actions.add_child(_primary)
	_primary.pressed.connect(_act)
	_primary.text = row.action + (" · %d코인" % (row.price * _quantity) if row.kind == "item" else "")
	_primary.disabled = not row.ready
	if row.kind == "item":
		_primary.disabled = not row.ready or GameState.coins < row.price * _quantity
		if row.count > 0:
			var slotted: bool = GameState.item_slots.has(row.id)
			var empty_slot: bool = GameState.item_slots.has("")
			_item_equip = Design.button("장착 중" if slotted else ("소지품에 장착" if empty_slot else "첫 소지품과 교체"),"paper",Design.FS_BODY)
			_item_equip.custom_minimum_size.y = Design.BTN_MIN_H
			_item_equip.disabled = slotted
			_item_equip.pressed.connect(_equip_item.bind(row.id))
			_actions.add_child(_item_equip)
	if row.owned:
		_primary.text = "장착 중" if row.equipped else "바로 장착"
		_primary.disabled = row.equipped
		if row.kind == "skill" and not row.equipped:
			_primary.text = "바로 장착" if GameState.equipped_for(row.job).size() < GameState.skill_slots(row.job) else "첫 슬롯과 교체"
			if row.job != GameState.selected_job:
				_primary.text = "%s · %s" % [GameState.job_title(row.job,GameState.top_grade(row.job)),_primary.text]
	if row.kind == "sell":
		var excess: int = maxi(0,row.count-Catalog.reserve_for(row.id))
		_primary.text = "여유 %d개 판매 · +%d코인" % [excess,excess*row.price]
		var sell_all := Design.button("보호 재료 포함 전량 판매…","paper",Design.FS_CAPTION)
		sell_all.custom_minimum_size.y = Design.BTN_MIN_H
		sell_all.pressed.connect(_request_sell_all)
		_actions.add_child(sell_all)
	if row.kind == "skill" and row.owned:
		var names: Array[String] = []
		for sid in GameState.equipped_for(row.job): names.append(GameState.SKILLS[sid].name)
		_line("이 직업의 장착 스킬: " + (" · ".join(names) if not names.is_empty() else "없음"),"caption")

func _equip_item(id: String) -> void:
	if int(GameState.inventory.get(id,0)) <= 0 or GameState.item_slots.has(id): return
	var slot: int = GameState.item_slots.find("")
	if slot < 0: slot = 0
	GameState.item_slots[slot] = id
	if GameState.mode != "dev" and GameState.AUTOSAVE: GameState.save_game()
	_toast.text = "%s · 소지품 장착 완료" % GameState.CONSUMABLES[id].name
	_refresh()

func _act() -> void:
	var row := _row()
	if row.is_empty() or _primary.disabled: return
	var success := false
	if row.owned:
		match row.kind:
			"skill":
				var equipped: Array = GameState.equipped_for(row.job)
				if equipped.size() >= GameState.skill_slots(row.job): GameState.unequip_skill(row.job,equipped[0])
				success = GameState.equip_skill(row.job,row.id)
			"companion": GameState.equip_companion(row.id); success = true
			"craft", "grade":
				GameState.selected_job = row.id
				GameState.equipped_grade = GameState.top_grade(row.id)
				if GameState.mode != "dev" and GameState.AUTOSAVE: GameState.save_game()
				success = true
	else:
		match row.kind:
			"item":
				if row.ready and GameState.coins >= row.price * _quantity:
					for i in _quantity: success = GameState.buy_consumable(row.id)
			"skill": success = GameState.buy_skill(row.id)
			"companion": success = GameState.buy_companion(row.id)
			"craft": success = GameState.craft_job(row.id)
			"grade": success = GameState.craft_grade(row.id)
			"sell": success = GameState.sell_material(row.id, maxi(0,row.count-Catalog.reserve_for(row.id))) > 0
	if success:
		Sfx.play("coin")
		_toast.text = "%s · %s 완료" % [row.name, "장착" if row.owned else row.action]
	_refresh()

func _request_sell_all() -> void:
	var row := _row()
	if row.is_empty(): return
	_pending_sell = row.id
	_confirm.dialog_text = "%s %d개를 전부 팔아 %d코인을 받습니다.\n제작·합성 재료와 펄에게 줄 보석도 사라집니다." % [row.name,row.count,row.count*row.price]
	_confirm.popup_centered(Vector2i(560,240))

func _confirm_sell() -> void:
	if _pending_sell == "": return
	var gain: int = GameState.sell_material(_pending_sell,-1)
	_pending_sell = ""
	_toast.text = "판매 완료 · +%d코인" % gain
	_selected = ""
	_refresh()
