extends Control
## A persistent unlock story followed by one concrete next action.
const Content := preload("res://scripts/unlock_content.gd")
var stage := 0
func _ready() -> void:
	get_tree().paused = false
	stage = GameState.pending_event_stage
	if stage == 0:
		stage = GameState.pending_unlock_stage()
	GameState.pending_event_stage = 0
	if stage == 0:
		_continue()
		return
	# A quit on the result screen can leave the stage pointer before advancement.
	GameState.stage_minor = GameState.frontier_stage()
	GameState._check_stage_unlocks()
	if not GameState.unlock_seen.has(stage):
		if stage == 5:
			GameState.claim_pearl_intro()
		if not GameState.cheats.get("skip_events",false):
			Music.set_override("menu")
			var story := preload("res://scripts/story_player.gd").new()
			add_child(story)
			await story.play(Content.pages(stage))
			story.queue_free()
		GameState.finish_unlock(stage)
		if GameState.mode != "dev" and GameState.AUTOSAVE:
			GameState.save_game()
	_show_offer(Content.offer(stage))
func _show_offer(info: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/backgrounds/home_bg.png")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Design.PAPER_DEEP.darkened(0.4)
	add_child(bg)
	var width := minf(vp.x-Design.EDGE*2,960)
	var panel := PanelContainer.new()
	panel.position = Vector2((vp.x-width)*0.5,maxf(32,(vp.y-480)*0.5))
	panel.custom_minimum_size = Vector2(width,480)
	panel.add_theme_stylebox_override("panel",Design.panel_box())
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,Design.GAP_XL)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",Design.GAP_LG)
	margin.add_child(column)
	var tag := Design.label("새 소식  ·  1-%d에서 생긴 일"%stage,"caption",Design.CHEESE_DEEP)
	column.add_child(tag)
	var title := Design.label(info.title,"display_s",Design.INK)
	title.add_theme_constant_override("outline_size",0)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var body := Design.label(info.body,"body",Design.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.y = 112
	column.add_child(body)
	var action := Design.button(info.action,"cheese",Design.FS_TITLE)
	action.custom_minimum_size.y = 64
	action.pressed.connect(_open.bind(info))
	column.add_child(action)
	var home := Design.button("집으로","paper",Design.FS_BODY)
	home.custom_minimum_size.y = 56
	home.pressed.connect(_continue)
	column.add_child(home)
	VoiceBlip.notify()
func _open(info: Dictionary) -> void:
	if stage == 3 and GameState.owns_job("sheriff"):
		GameState.selected_job = "sheriff"
		GameState.equipped_grade = GameState.top_grade("sheriff")
	GameState.shop_focus = info.get("tab","suggest")
	if GameState.mode != "dev":
		GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/%s.tscn"%info.target)
func _continue() -> void:
	get_tree().change_scene_to_file("res://scenes/home.tscn")
