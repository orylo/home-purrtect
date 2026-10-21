extends Node
## Drives the existing Enemy damage/reward contract; all timers pause with combat.
const Pattern := preload("res://scripts/boss_pattern.gd")
const Attack := preload("res://scripts/boss_attack.gd")
const Shot := preload("res://scenes/enemy_bullet.tscn")
var enemy: Node2D
var pattern: RefCounted
var _start := Vector2.ZERO
var _target_x := 300.0
var _contact_cd := 0.0
var _fired := 0
var _pass_warning := false
var _snake_side := 1.0
var _snake_land := Vector2.ZERO
var _snake_struck := false
var _shot_pending := false
var _shot_target: Node2D
var _last_phase := 1
var _phase_flash := 0.0
const EMIT_OFFSET := Vector2(-105,44) # v2 shoot frame 2: muzzle at (151,300)
const RELEASE_FRAME := 2
# v3 frame-3 contact pixels measured on the 768x512 contact sheet.
const SNAKE_CONTACT_X := {"bite":95.0,"tail":182.0,"dive":180.0}
var _bar: ProgressBar
var _hint: Label
var _title: Label
const HINTS := {"charge":"부릉부릉!  ·  점프로 피하세요", "nuts":"너트 투척!  ·  옆으로 이동하세요", "oil":"기름 주의!  ·  표시 밖으로 이동하세요", "parts":"부품 낙하!  ·  바닥의 표시를 피하세요", "bite":"물기 준비!  ·  점프하거나 물러나세요", "tail":"꼬리가 옵니다!  ·  점프로 피하세요", "venom":"독액 주의!  ·  표시 밖으로 이동하세요", "dive":"머리 위를 조심!  ·  표시 밖으로 이동하세요", "coil":"가운데로!  ·  가장자리를 피하세요"}
func _ready() -> void:
	enemy = get_parent()
	pattern = Pattern.new(enemy._id)
	enemy.collision_mask = 0
	enemy.collision_layer = 0
	_start = enemy.position
	var ui := CanvasLayer.new()
	ui.layer = 15
	add_child(ui)
	var box := VBoxContainer.new()
	box.position = Vector2(Design.EDGE,88)
	box.add_theme_constant_override("separation", Design.GAP_XS)
	box.size.x = 496
	ui.add_child(box)
	_title = Design.label(enemy._ename, "title", Design.PAPER)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	var center := CenterContainer.new()
	box.add_child(center)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(440,24)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", Design.card_box(Design.INK,3,12))
	_bar.add_theme_stylebox_override("fill", Design.card_box(Design.RED,2,12))
	center.add_child(_bar)
	_hint = Design.label("", "body", Design.PAPER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 496
	box.add_child(_hint)
func tick(delta: float) -> void:
	if enemy.dead:
		return
	if enemy._stun_timer > 0.0:
		enemy.anim.pause()
		enemy._stun_timer = maxf(0.0, enemy._stun_timer - delta)
		_hint.text = "쥐덫에 걸렸어요! 지금 반격하세요!"
		_bar.value = enemy.health / enemy.max_health * 100.0
		return
	enemy.anim.speed_scale = enemy._eslow_factor if enemy._eslow_timer > 0.0 else 1.0
	if not enemy.anim.is_playing():
		if enemy._id == "boss_snake" and pattern.state == "recover":
			_play("recover")
		else:
			enemy.anim.play()
	if enemy._eslow_timer > 0.0:
		enemy._eslow_timer -= delta
		delta *= enemy._eslow_factor
	_contact_cd = maxf(0.0, _contact_cd - delta)
	var changed: bool = pattern.step(delta, enemy.health / enemy.max_health)
	_phase_flash = maxf(0.0, _phase_flash - delta)
	if pattern.phase != _last_phase:
		_last_phase = pattern.phase
		_phase_flash = 0.8
		Fx.request_shake(10.0)
		Sfx.play("swing")
	var p := get_tree().get_first_node_in_group("player")
	var vp: Vector2 = enemy.get_viewport_rect().size
	var gy: float = Layout.ground_y()
	if changed:
		_start = enemy.position
		_fired = 0
		_shot_pending = false
		if enemy._id == "boss_snake":
			_snake_transition(vp, gy, p)
		if pattern.state == "warn":
			if enemy._id != "boss_snake":
				_target_x = clampf(p.position.x if p != null else vp.x * 0.3, 90.0, vp.x * 0.67)
			enemy.anim.flip_h = _snake_side < 0.0 if enemy._id == "boss_snake" else false
			_play("warn")
			_begin_warning(vp)
		if pattern.state == "attack":
			_play("attack")
			Sfx.play("swing")
		elif pattern.state == "recover":
			enemy.anim.flip_h = _snake_side < 0.0 if enemy._id == "boss_snake" else false
			_play("recover")
		elif pattern.state == "retreat":
			_play("slither" if enemy._id == "boss_snake" else "walk")
	_pass_warning = false
	var t: float = pattern.progress()
	if enemy._id == "boss_snake":
		_snake_tick(t, vp, gy, p)
	else:
		_car_tick(t, vp, gy, p, delta)
	enemy.anim.modulate = Color.WHITE if pattern.vulnerable() or enemy._id == "boss_snake" else Color(0.72,0.72,0.72)
	if pattern.state == "warn" or _pass_warning:
		enemy.anim.modulate = Color.WHITE.lerp(Design.RED, 0.35 + sin(pattern.elapsed * 24) * 0.25)
	_bar.value = enemy.health / enemy.max_health * 100.0
	_title.text = "%s  ·  %d페이즈" % [enemy._ename,pattern.phase]
	_hint.text = "지금 반격하세요!" if pattern.vulnerable() else String(HINTS.get(pattern.attack,""))
	if enemy._id == "boss_snake" and pattern.state == "recover":
		_hint.text = "지금 머리를 공격하세요!"
	if enemy._id == "boss_snake" and pattern.state == "warn":
		_hint.text = ("위에서 내려옵니다!" if pattern.attack == "dive" else (("오른쪽" if _snake_side > 0.0 else "왼쪽") + "에서 옵니다!")) + "  ·  " + String(HINTS.get(pattern.attack, ""))
	_hint.modulate = Design.CHEESE if pattern.vulnerable() else Color.WHITE
	if _phase_flash > 0.0:
		_title.modulate = Design.RED if fmod(_phase_flash, 0.2) > 0.1 else Design.CHEESE
		_hint.text = "더 거세졌어요! 다음 공격을 조심하세요!"
	else:
		_title.modulate = Color.WHITE
	enemy.queue_redraw()
func _car_tick(t: float, vp: Vector2, gy: float, p: Node2D, delta: float) -> void:
	match pattern.state:
		"enter":
			enemy.position = _start.lerp(Vector2(vp.x * 0.70,gy), t)
		"retreat":
			enemy.position = _start.lerp(Vector2(vp.x + 280,gy), t)
		"warn":
			enemy.position = Vector2(_rest_x(vp),gy)
		"attack":
			_attack_tick(t, vp, gy, p)
		"recover":
			var px: float = p.position.x if p != null else vp.x * 0.35
			var rx := clampf(px + 290.0, vp.x * 0.38, _rest_x(vp))
			enemy.position = enemy.position.move_toward(Vector2(rx,gy), 650.0 * delta)

func _play(name: String) -> void:
	if enemy.anim.sprite_frames.has_animation(name):
		enemy.anim.play(name)
func _begin_warning(vp: Vector2) -> void:
	if enemy._id == "boss_snake":
		# The visible body owns snake contact; this footprint is warning only.
		_hazard(_target_x, 210.0 if pattern.attack == "dive" else 300.0, "snake_" + pattern.attack, pattern.duration + 0.9, 0.3, 0.0)
		return
	match pattern.attack:
		"parts", "dive":
			# Three fixed lanes; at least one neighboring lane is always free.
			for i in 3:
				_hazard(clampf(_target_x + (i-1)*260.0,80.0,vp.x*0.72), 110.0, pattern.attack, pattern.duration + i*0.25, 0.3, enemy.damage)
		"oil", "venom":
			_hazard(_target_x, 180.0, pattern.attack, pattern.duration, 2.2, enemy.damage * 0.35)
		"tail":
			for i in 5:
				_hazard(100.0+i*vp.x*0.13, vp.x*0.14, "tail", pattern.duration + i*0.18, 0.2, enemy.damage * 0.7)
		"coil":
			_hazard(vp.x * 0.12, vp.x * 0.24, "coil", pattern.duration, 1.5, enemy.damage * 0.6)
			_hazard(vp.x * 0.70, vp.x * 0.18, "coil", pattern.duration, 1.5, enemy.damage * 0.6)
		_:
			pass
func _hazard(x: float, width: float, kind: String, warn: float, active: float, dmg: float) -> void:
	var h := Attack.new()
	if kind.begins_with("snake_"):
		h.entry_side = _snake_side
	h.boss = enemy
	h.x = x
	h.width = width
	h.kind = kind
	h.warning = warn
	h.active = active
	h.damage = dmg
	enemy.get_parent().add_child(h)
func _attack_tick(t: float, vp: Vector2, gy: float, p: Node2D) -> void:
	var a: String = pattern.attack
	if a in ["charge", "bite"]:
		var runs: int = 2 if pattern.phase == 2 else 1
		var segment := mini(int(t * runs), runs-1)
		var u := fmod(t*runs,1.0)
		# First 22% of each pass is another readable wind-up.
		_pass_warning = u < 0.35
		# Pose is synchronized to this pass, including its wind-up and recoil.
		enemy.anim.animation = "attack"
		enemy.anim.frame = mini(int(u * 6.0 + 0.0001), 5)
		enemy.anim.pause()
		var travel := clampf((u-0.35)/0.6,0,1)
		var left := lerpf(_rest_x(vp),80.0,travel)
		enemy.position = Vector2(left if segment == 0 else vp.x-left,gy)
		enemy.anim.flip_h = segment > 0
		if p != null and u >= 0.35 and u <= 0.95 and _contact_cd <= 0.0:
			if _contact_hits(p, gy):
				p.take_damage(enemy.damage)
				_contact_cd = 0.8
	elif a == "nuts":
		enemy.position = Vector2(_rest_x(vp),gy)
		var count := 3 if pattern.phase == 2 else 2
		if _fired < count and t >= float(_fired)/count:
			_shot_target = p
			_shot_pending = true
			_play("shoot")
			enemy.anim.frame = 0
			_fired += 1
		if _shot_pending and enemy.anim.animation == "shoot" and enemy.anim.frame >= RELEASE_FRAME:
			_shot_pending = false
			_fire_nut(_shot_target)
	elif a in ["dive", "parts"]:
		enemy.position = Vector2(vp.x + 350,gy)
	else:
		enemy.position = Vector2(_rest_x(vp),gy)
func _fire_nut(p: Node2D) -> void:
	if p == null:
		return
	var b := Shot.instantiate()
	# Shoe hood nozzle (sprite measurement is documented in art manifest).
	b.position = enemy.position + enemy.anim.position + EMIT_OFFSET*enemy.anim.scale.x
	b.add_to_group("boss_shots")
	b.set_meta("boss_id",enemy.get_instance_id())
	b.shape = "stone"
	enemy.get_parent().add_child(b)
	var to: Vector2 = p.position + Vector2(0,-70) - b.position
	var flight := 0.9
	b.setup(Vector2(to.x/flight,(to.y-0.5*900.0*flight*flight)/flight),enemy.damage*0.6,"",Design.PAPER_DEEP,900.0)
func vulnerable() -> bool:
	return pattern != null and (pattern.vulnerable() or enemy._stun_timer > 0.0)

# Sprite alpha is about 400px wide; inset its resting position to keep the tail/exhaust on screen.
func _rest_x(vp: Vector2) -> float:
	return vp.x - 235.0 * enemy._sprite_sc - Design.EDGE

func _contact_hits(p: Node2D, gy: float) -> bool:
	# Contact is the low chassis / striking jaw, not the entire enlarged incoming-shot area.
	# A 105px jump clears either sweep; the broader silhouette never becomes a wall.
	var facing := 1.0 if enemy.anim.flip_h else -1.0
	var center: float = enemy.position.x + facing * 55.0 * enemy._sprite_sc
	var reach: float = (105.0 if enemy._id == "boss_fungus" else 100.0) * enemy._sprite_sc
	return absf(p.position.x - center) < reach and gy - p.position.y < 105.0

# All snake movement is bounded by a locked destination captured at warning start.
# There is no collision during exit, hidden warning, wind-up or recovery.
func _snake_outside(vp: Vector2) -> Vector2:
	return Vector2(vp.x + 1000.0 * enemy._sprite_sc if _snake_side > 0.0 else -1000.0 * enemy._sprite_sc, Layout.ground_y())

func _snake_transition(vp: Vector2, gy: float, p: Node2D) -> void:
	if pattern.state == "warn":
		_target_x = clampf(p.position.x if p != null else vp.x * 0.4, 130.0, vp.x - 130.0)
		_snake_land = Vector2(_target_x, gy)
		enemy.position = _snake_outside(vp)
	elif pattern.state == "retreat":
		# Exit toward the nearest edge; next entry alternates explicitly.
		_snake_side = -_snake_side
		_play("slither")
	elif pattern.state == "attack":
		_snake_struck = false
		_play("attack" if pattern.attack == "bite" else pattern.attack)
	elif pattern.state == "recover":
		enemy.position = _snake_land
		enemy.anim.flip_h = _snake_side < 0.0

func _snake_tick(t: float, vp: Vector2, gy: float, p: Node2D) -> void:
	# Root is the vulnerable head, so melee, bullets and warning share its location.
	var anchor: float = float(SNAKE_CONTACT_X.get(pattern.attack,130.0)) if pattern.state == "attack" else 130.0
	var facing := -1.0 if enemy.anim.flip_h else 1.0
	enemy.anim.position.x = (384.0-anchor) * enemy._sprite_sc * facing
	match pattern.state:
		"enter":
			enemy.position = _start.lerp(Vector2(vp.x * 0.70, gy), t)
		"retreat":
			enemy.position = _start.lerp(_snake_outside(vp), t)
			enemy.anim.flip_h = _snake_side > 0.0
			enemy.anim.position.x = (384.0-anchor) * enemy._sprite_sc * (-1.0 if enemy.anim.flip_h else 1.0)
		"warn":
			enemy.position = _snake_outside(vp)
			var direction := "오른쪽" if _snake_side > 0.0 else "왼쪽"
			_hint.text = direction + "에서 옵니다!"
		"attack":
			var name := "attack" if pattern.attack == "bite" else String(pattern.attack)
			var frame := mini(int(t * 6.0), 5)
			if enemy.anim.sprite_frames.has_animation(name):
				enemy.anim.animation = name
				enemy.anim.frame = frame
				enemy.anim.pause()
			enemy.anim.flip_h = _snake_side < 0.0
			enemy.anim.position.x = (384.0-anchor) * enemy._sprite_sc * _snake_side
			# Frames 0..2 travel safely; frame 3 is the fully extended strike.
			var arrival := clampf(t / 0.5, 0.0, 1.0)
			if pattern.attack == "dive":
				enemy.position = Vector2(_snake_land.x, lerpf(-550.0, gy, arrival))
			else:
				enemy.position = _snake_outside(vp).lerp(_snake_land, arrival)
			if frame == 3 and not _snake_struck:
				_snake_struck = true
				if p != null and _snake_contact_hits(p, gy):
					p.take_damage(enemy.damage)
		"recover":
			enemy.position = _snake_land

func _snake_contact_hits(p: Node2D, gy: float) -> bool:
	var height := gy - p.position.y
	var half_width := 105.0 if pattern.attack == "dive" else 150.0
	return absf(p.position.x - _target_x) < half_width and height < (140.0 * enemy._sprite_sc if pattern.attack == "dive" else 105.0)
