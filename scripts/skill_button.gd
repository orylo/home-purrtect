extends Control
## 전투 중 스킬 발동 (로드맵 5단계) - HUD 스킬칸 1~4 (터치/클릭) + 키 skill_1~4.
##   장착 슬롯(GameState.equipped_for(현재 직업))대로 발동, 슬롯별 쿨타임.
##   실제 효과와 같은 대상·시간을 따르는 카툰 신호. 슬롯 그림은 bottom_hud가 담당.

var _cues: Array[Dictionary] = []

var _cd := [0.0, 0.0, 0.0, 0.0]       # 슬롯별 남은 쿨타임
var _cd_max := [0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	for cue in _cues:
		cue.age += delta
	_cues = _cues.filter(func(c: Dictionary) -> bool: return c.age < c.life and is_instance_valid(c.actor))
	if not _cues.is_empty():
		queue_redraw()
	elif _was_drawing:
		queue_redraw()
	_was_drawing = not _cues.is_empty()
	for i in range(4):
		if _cd[i] > 0.0:
			_cd[i] -= delta
		if Input.is_action_just_pressed("skill_%d" % (i + 1)):
			_try(i)


func _input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pos = event.position
	else:
		return
	var skills: Array = Layout.bottom_row(size)["skills"]
	for i in skills.size():
		if pos.distance_to(skills[i]) <= Layout.SKILL_BTN_R:
			_try(i)
			break


## bottom_hud가 쿨다운 표시에 사용
func cd_left(i: int) -> float:
	return _cd[i] if i >= 0 and i < 4 else 0.0


func _try(slot: int) -> void:
	if slot < 0 or slot >= 4 or _cd[slot] > 0.0:
		return
	var eq: Array = GameState.equipped_for(GameState.selected_job)
	if slot >= eq.size():
		return
	var sid: String = eq[slot]
	if not GameState.SKILLS.has(sid):
		return
	_activate(sid)
	var cd := float(GameState.SKILLS[sid]["cd"])
	_cd[slot] = cd
	_cd_max[slot] = cd


func _activate(sid: String) -> void:
	var s: Dictionary = GameState.SKILLS[sid]
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var val := GameState.skill_value(sid)
	var kind := String(s["kind"])
	match kind:
		"guard":      player.apply_guard(float(s["dur"]), float(s["pct"]))
		"selfbuff":   player.apply_encore(float(s["dur"]))
		"platestorm": _plates(player, val, s)
		"slowfield":
			var field := preload("res://scripts/skill_wax.gd").new()
			field.position = Vector2(player.global_position.x, Layout.ground_y())
			field.width = float(s["width"])
			field.life = float(s["dur"])
			field.factor = 1.0 - float(s["pct"])
			player.get_parent().add_child(field)
		"barrage":    _barrage(player, val, float(s.get("delay", 1.0)))
		_:
			for e in _alive(kind in ["stagger","knockback","aoe_slow"]):
				match kind:
					"stagger":   e.take_damage(1.0, 140.0, float(s["dur"]), false)
					"knockback": e.take_damage(val, 320.0, 0.0, false)
					"aoe_slow":
						e.take_damage(val, 60.0, 0.0, false)
						if e.has_method("apply_slow"):
							e.apply_slow(float(s["slow_dur"]), 0.5)
					"stun":
						if e.has_method("apply_stun"):
							e.apply_stun(float(s["dur"]))
	var life := float(s["dur"]) if kind in ["guard","selfbuff"] else (float(s["delay"]) if kind == "barrage" else 0.65)
	_cue("support_call" if kind == "barrage" else kind, player, life, String(s["name"]))
	if kind not in ["guard","selfbuff","slowfield","platestorm"]:
		for target in _alive(kind in ["stagger","knockback","aoe_slow"]):
			_cue(kind, target, life if kind == "barrage" else 0.65)
	Fx.request_shake(6.0)


## 지원 요청: delay초 후 화면 전체 광역딜
func _barrage(player: Node, amount: float, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(player) and player.has_method("aoe_damage"):
		player.aoe_damage(amount)
		_cue("support_hit", player, 0.5)
		for target in _alive(false):
			_cue("support_hit", target, 0.5)
			Fx.burst("impact_flash", target.global_position + Vector2(0,-90), 0.6, 49)
		Fx.request_shake(9.0)


## 살아있는 적(앞쪽만 옵션)
func _alive(front_only: bool) -> Array:
	var player := get_tree().get_first_node_in_group("player")
	var px: float = (player as Node2D).global_position.x if player else -99999.0
	var out: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		if front_only and (e as Node2D).global_position.x < px:
			continue
		out.append(e)
	return out


# Instant skills leave only a short impact cue; guard/encore follow the actor for their real duration.
var _was_drawing := false
func _cue(kind: String, actor: Node2D, life: float, title: String = "") -> void:
	_cues.append({"kind":kind,"actor":actor,"life":life,"age":0.0,"title":title})
	queue_redraw()

func _draw() -> void:
	for cue in _cues:
		var actor: Node2D = cue.actor
		if not is_instance_valid(actor): continue
		var age: float = cue.age
		var life: float = cue.life
		var kind: String = cue.kind
		var point: Vector2 = actor.global_position
		var fade := minf(1.0, (life-age)*5.0)
		draw_set_transform(point)
		if not String(cue.title).is_empty() and age < 0.75:
			var at := Vector2(-110,-270-age*25)
			draw_string_outline(Design.FONT_TITLE,at,cue.title,HORIZONTAL_ALIGNMENT_CENTER,220,Design.FS_BODY,4,Color(Design.INK,fade))
			draw_string(Design.FONT_TITLE,at,cue.title,HORIZONTAL_ALIGNMENT_CENTER,220,Design.FS_BODY,Color(Design.PAPER,fade))
		match kind:
			"guard":
				var shield := PackedVector2Array([Vector2(30,-170),Vector2(85,-185),Vector2(140,-170),Vector2(133,-100),Vector2(85,-60),Vector2(37,-100)])
				draw_colored_polygon(shield,Color(Design.BLUE,0.7*fade))
				shield.append(shield[0]); draw_polyline(shield,Color(Design.INK,fade),6,true)
				draw_line(Vector2(85,-163),Vector2(85,-95),Color(Design.PAPER,fade),8,true)
				draw_line(Vector2(57,-135),Vector2(113,-135),Color(Design.PAPER,fade),8,true)
			"selfbuff", "stun", "aoe_slow":
				for i in 4:
					var a := age*3.0 + i*TAU/4
					_note(Vector2(cos(a)*85,-130+sin(a)*55),Design.CHEESE if kind=="selfbuff" else Design.TEAL,fade)
			"knockback":
				for i in 3:
					var yy := -35.0-i*42.0
					_stroke(Vector2(-100+age*200,yy),Vector2(30+age*200,yy-25),Design.PAPER,fade,8)
			"barrage":
				var yy := -210.0+sin(age*12)*8
				_stroke(Vector2(-35,yy-35),Vector2(0,yy),Design.RED,fade,7)
				_stroke(Vector2(35,yy-35),Vector2(0,yy),Design.RED,fade,7)
			"stagger", "support_hit":
				var radius := 30+age*170
				draw_arc(Vector2(0,-100),radius,-PI*0.7,PI*0.7,24,Color(Design.INK,fade),10,true)
				draw_arc(Vector2(0,-100),radius,-PI*0.7,PI*0.7,24,Color(Design.CHEESE,fade),5,true)
		draw_set_transform(Vector2.ZERO)

func _stroke(a: Vector2, b: Vector2, color: Color, fade: float, width: float) -> void:
	draw_line(a,b,Color(Design.INK,fade),width+5,true)
	draw_line(a,b,Color(color,fade),width,true)

func _note(at: Vector2, color: Color, fade: float) -> void:
	draw_circle(at,11,Color(Design.INK,fade))
	draw_circle(at,7,Color(color,fade))
	_stroke(at+Vector2(7,0),at+Vector2(7,-37),color,fade,5)
	_stroke(at+Vector2(7,-37),at+Vector2(25,-28),color,fade,5)

func _plates(player: Node2D, amount: float, spec: Dictionary) -> void:
	var count := int(spec["shots"])
	for i in count:
		var shot := preload("res://scenes/bullet.tscn").instantiate()
		var angle := deg_to_rad(-float(spec["spread"]) + float(i)/(count-1)*float(spec["spread"]))
		shot.position = player.global_position + Vector2(45,-110)
		shot.setup({"mode":"straight","shape":"plate","dmg":amount,"dir":Vector2.from_angle(angle),"speed":850.0})
		shot.add_to_group("skill_plates")
		player.get_parent().add_child(shot)
