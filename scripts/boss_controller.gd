extends Node
## Drives the existing Enemy damage/reward contract; all timers pause with combat.
const Pattern := preload("res://scripts/boss_pattern.gd")
const Attack := preload("res://scripts/boss_attack.gd")
const CarTells := preload("res://scripts/car_tells.gd")
const Shot := preload("res://scenes/enemy_bullet.tscn")
var enemy: Node2D
var pattern: RefCounted
var _start := Vector2.ZERO
var _target_x := 300.0
var _fired := 0
var _pass_warning := false
var _car_side := 1.0
var _car_land := Vector2.ZERO
var _car_origin := Vector2.ZERO
var _car_serial := 0
var _car_tells: Node2D
var _car_beep_clock := 0.0
var _car_sound_played := false
# v4 768px sheets: drive3 front(145,400), brake2 front(160,410), reverse3 rear(632,430).
const CAR_CONTACT_FRAMES := {"charge":3, "brake":2, "reverse":3}
const CAR_CONTACT_X := {"charge":239.0, "brake":224.0, "reverse":248.0}
var _snake_side := 1.0
var _snake_land := Vector2.ZERO
var _snake_struck := false
var _last_phase := 1
var _phase_flash := 0.0
const EMIT_OFFSET := Vector2(-235,64) # v4 shoot frame1: muzzle at (149,320), canvas center(384,256)
const RELEASE_FRAME := 1
# v3 frame-3 contact pixels measured on the 768x512 contact sheet.
const SNAKE_CONTACT_X := {"bite":95.0,"tail":182.0,"dive":180.0}
var _bar: ProgressBar
var _hint: Label
var _title: Label
var _heat: Label
const HINTS := {"charge":"돌진!  ·  점프로 피하세요", "brake":"급브레이크!  ·  점프하거나 표시 밖으로 피하세요", "reverse":"후진 돌진!  ·  뒷범퍼를 점프로 피하세요", "nuts":"너트 투척!  ·  옆으로 이동하세요", "oil":"기름 주의!  ·  표시 밖으로 이동하세요", "parts":"부품 낙하!  ·  바닥의 표시를 피하세요", "bite":"물기 준비!  ·  점프하거나 물러나세요", "tail":"꼬리가 옵니다!  ·  점프로 피하세요", "venom":"독액 주의!  ·  표시 밖으로 이동하세요", "dive":"머리 위를 조심!  ·  표시 밖으로 이동하세요", "coil":"가운데로!  ·  가장자리를 피하세요"}
func _ready() -> void:
	enemy = get_parent()
	pattern = Pattern.new(enemy._id)
	enemy.collision_mask = 0
	enemy.collision_layer = 0
	_start = enemy.position
	if enemy._id == "boss_fungus":
		var hero := get_tree().get_first_node_in_group("player")
		if hero != null:
			hero.z_index = maxi(hero.z_index, 1) # Keep Cheese readable in front of the enlarged car.
		_car_tells = CarTells.new()
		enemy.add_child(_car_tells)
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
	if enemy._id == "boss_fungus":
		_heat = Design.label("엔진 열 0/3", "body", Design.CHEESE)
		_heat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_heat.add_theme_stylebox_override("normal", Design.card_box(Design.INK, 2, 8))
		box.add_child(_heat)
	_hint = Design.label("", "body", Design.PAPER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 496
	box.add_child(_hint)
func tick(delta: float) -> void:
	if enemy.dead:
		return
	if enemy._stun_timer > 0.0:
		if _car_tells != null: _car_tells.freeze(true)
		enemy.anim.pause()
		enemy._stun_timer = maxf(0.0, enemy._stun_timer - delta)
		_hint.text = "쥐덫에 걸렸어요! 지금 반격하세요!"
		_bar.value = enemy.health / enemy.max_health * 100.0
		return
	if _car_tells != null: _car_tells.freeze(false)
	enemy.anim.speed_scale = enemy._eslow_factor if enemy._eslow_timer > 0.0 else 1.0
	if not enemy.anim.is_playing():
		if pattern.state == "recover":
			_play("breakdown" if enemy._id == "boss_fungus" and pattern.overheated else "recover")
		else:
			enemy.anim.play()
	if enemy._eslow_timer > 0.0:
		enemy._eslow_timer -= delta
		delta *= enemy._eslow_factor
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
		if enemy._id == "boss_snake":
			_snake_transition(vp, gy, p)
		else:
			_car_transition(vp, gy, p)
		if pattern.state == "warn":
			enemy.anim.flip_h = _snake_side < 0.0 if enemy._id == "boss_snake" else (_car_side > 0.0 if pattern.attack == "reverse" else _car_side < 0.0)
			_play("warn")
			_begin_warning(vp)
		if pattern.state == "attack":
			_play("attack")
			Sfx.play("swing")
		elif pattern.state == "recover":
			enemy.anim.flip_h = _snake_side < 0.0 if enemy._id == "boss_snake" else (_car_side > 0.0 if pattern.attack == "reverse" else _car_side < 0.0)
			_play("breakdown" if enemy._id == "boss_fungus" and pattern.overheated else "recover")
		elif pattern.state == "retreat":
			_play("slither" if enemy._id == "boss_snake" else "drive")
	_pass_warning = false
	var t: float = pattern.progress()
	if enemy._id == "boss_snake":
		_snake_tick(t, vp, gy, p)
	else:
		_car_tick(t, vp, gy, p, delta)
		_car_tell_tick(delta, vp, gy)
	enemy.anim.modulate = Color.WHITE if pattern.vulnerable() or enemy._id == "boss_snake" else Color(0.72,0.72,0.72)
	if pattern.state == "warn" or _pass_warning:
		enemy.anim.modulate = Color.WHITE.lerp(Design.RED, 0.35 + sin(pattern.elapsed * 24) * 0.25)
	_bar.value = enemy.health / enemy.max_health * 100.0
	_title.text = "%s  ·  %d페이즈" % [enemy._ename,pattern.phase]
	if enemy._id == "boss_fungus":
		_heat.text = "엔진 열 %d/3" % (3 if pattern.overheated and pattern.state == "recover" else pattern.car_heat)
		_heat.modulate = Design.RED if pattern.overheated and pattern.state == "recover" else Color.WHITE
	_hint.text = "지금 반격하세요!" if pattern.vulnerable() else String(HINTS.get(pattern.attack,""))
	if enemy._id == "boss_snake" and pattern.state == "recover":
		_hint.text = "지금 머리를 공격하세요!"
	if enemy._id == "boss_fungus" and pattern.state == "warn":
		_hint.text = ("오른쪽" if _car_side > 0.0 else "왼쪽") + "에서 " + String(HINTS.get(pattern.attack, ""))
	if enemy._id == "boss_snake" and pattern.state == "warn":
		_hint.text = ("위에서 내려옵니다!" if pattern.attack == "dive" else (("오른쪽" if _snake_side > 0.0 else "왼쪽") + "에서 옵니다!")) + "  ·  " + String(HINTS.get(pattern.attack, ""))
	if enemy._id == "boss_fungus" and pattern.state == "recover" and pattern.overheated:
		_hint.text = "엔진 과열! 6초 동안 반격하세요!"
	_hint.modulate = Design.CHEESE if pattern.vulnerable() else Color.WHITE
	if _phase_flash > 0.0:
		_title.modulate = Design.RED if fmod(_phase_flash, 0.2) > 0.1 else Design.CHEESE
		_hint.text = "더 거세졌어요! 다음 공격을 조심하세요!"
	else:
		_title.modulate = Color.WHITE
	enemy.queue_redraw()
func _car_outside(vp: Vector2) -> Vector2:
	return Vector2(vp.x + 600.0 * enemy._sprite_sc if _car_side > 0.0 else -600.0 * enemy._sprite_sc, Layout.ground_y())

func _car_transition(vp: Vector2, gy: float, p: Node2D) -> void:
	if pattern.state == "retreat":
		# Leave by the opposite edge; that edge becomes the next entrance.
		_car_side = -_car_side
		_car_origin = enemy.position
	elif pattern.state == "warn":
		_car_beep_clock = 0.0
		_car_sound_played = false
		_target_x = clampf(p.position.x if p != null else vp.x * 0.4, 120.0, vp.x - 120.0)
		var margin := minf(335.0 * enemy._sprite_sc + Design.EDGE, vp.x * 0.45)
		var offset := -170.0 if pattern.attack == "charge" else 150.0
		_car_land = Vector2(clampf(_target_x + _car_side * offset, margin, vp.x-margin), gy)
		_car_origin = _car_outside(vp)
		_car_serial += 1
		enemy.position = _car_origin
	elif pattern.state == "attack":
		_fired = 0
		if pattern.attack not in ["charge","brake","reverse"]:
			enemy.position = _car_land
		_car_origin = enemy.position
	elif pattern.state == "recover":
		# A fixed accessible stop, with no chasing or residual contact damage.
		if pattern.attack in ["charge","brake","reverse"]:
			enemy.position = _car_land
		_car_land = enemy.position

func _car_pose(name: String, frame: int) -> void:
	var selected := name if enemy.anim.sprite_frames.has_animation(name) else "attack"
	enemy.anim.animation = selected
	enemy.anim.frame = mini(frame, enemy.anim.sprite_frames.get_frame_count(selected)-1)
	enemy.anim.pause()

func _car_tick(t: float, vp: Vector2, gy: float, p: Node2D, _delta: float) -> void:
	match pattern.state:
		"enter":
			enemy.position = _start.lerp(Vector2(vp.x * 0.70,gy), t)
		"retreat":
			enemy.anim.flip_h = _car_side > 0.0
			enemy.position = _car_origin.lerp(_car_outside(vp), t)
		"warn":
			if pattern.attack in ["charge","brake","reverse"]:
				enemy.position = _car_outside(vp)
				_car_pose("drive" if pattern.attack == "charge" else pattern.attack,int(pattern.elapsed*4.0)%2)
			else:
				_play("drive")
				enemy.position = _car_origin.lerp(_car_land,t)
		"attack":
			_car_attack_tick(t, vp, gy, p)
		"recover":
			enemy.position = _car_land
			if pattern.overheated:
				_car_pose("breakdown",mini(int(pattern.elapsed*4.0),5))

func _car_attack_tick(t: float, _vp: Vector2, gy: float, p: Node2D) -> void:
	var a: String = pattern.attack
	if a in ["charge","brake","reverse"]:
		enemy.anim.flip_h = _car_side > 0.0 if a == "reverse" else _car_side < 0.0
		# Preparation poses remain harmless; the measured contact pose owns the ram.
		var contact_frame: int = CAR_CONTACT_FRAMES[a]
		var frame := mini(int(t / 0.35 * contact_frame),contact_frame-1) if t < 0.35 else (contact_frame if t < 0.78 else mini(contact_frame+1+int((t-0.78)/0.22*(5-contact_frame)),5))
		_car_pose("drive" if a == "charge" else a, frame)
		var travel := clampf((t-0.35)/0.43,0.0,1.0)
		if a == "brake": travel = 1.0 - pow(1.0-travel,3.0)
		enemy.position = _car_origin.lerp(_car_land,travel)
		if frame == contact_frame and p != null and _fired == 0 and _car_contact_hits(p,gy):
			p.take_damage(enemy.damage)
			_fired = 1
	elif a == "nuts":
		# Advance the six actual shoot poses explicitly, so slowing/stunning never
		# desynchronizes the muzzle release from the pattern clock.
		var count := 3 if pattern.phase == 2 else 2
		var shot_time := minf(t * 2.0,1.0)
		var volley := mini(int(shot_time * count),count-1)
		var u := shot_time * count - volley
		var frame := mini(int(u * 6.0),5)
		_car_pose("shoot",frame)
		if frame >= RELEASE_FRAME and _fired <= volley:
			_fire_nut(p)
			_fired = volley + 1
	elif a == "parts":
		_car_pose("breakdown",mini(int(t*6.0),5))

func _car_tell_tick(delta: float, vp: Vector2, gy: float) -> void:
	var anticipation: bool = pattern.state == "warn" or (pattern.state == "attack" and pattern.progress() < 0.35)
	_car_tells.heat_level = 3 if pattern.overheated and pattern.state == "recover" else pattern.car_heat
	_car_tells.facing = 1.0 if enemy.anim.flip_h else -1.0
	# The measured nozzle follows scale and mirroring; steam stays just above it.
	var offset := Vector2(EMIT_OFFSET.x,EMIT_OFFSET.y-25.0)
	if enemy.anim.flip_h: offset.x = -offset.x
	_car_tells.nozzle = enemy.anim.position + offset * enemy._sprite_sc
	_car_tells.edge_kind = pattern.attack if anticipation and pattern.attack in ["charge","brake","reverse"] else ""
	_car_tells.entry_side = _car_side
	_car_tells.viewport_size = vp
	_car_tells.ground_y = gy
	_car_tells.tick(delta)
	if pattern.attack == "reverse" and anticipation:
		_car_beep_clock -= delta
		if _car_beep_clock <= 0.0:
			_car_tells.play_cue("car_reverse")
			_car_beep_clock += 0.45
	elif pattern.attack == "charge" and anticipation and not _car_sound_played:
		_car_tells.play_cue("car_engine")
		_car_sound_played = true
	elif pattern.attack == "brake" and pattern.state == "attack" and enemy.anim.frame == CAR_CONTACT_FRAMES["brake"] and not _car_sound_played:
		_car_tells.play_cue("car_brake")
		_car_sound_played = true

func _car_contact_hits(p: Node2D, gy: float) -> bool:
	var contact: float = float(CAR_CONTACT_X.get(pattern.attack,186.0)) * enemy._sprite_sc
	var x := enemy.position.x - _car_side * contact
	return absf(p.position.x-x) < 75.0 * enemy._sprite_sc and gy-p.position.y < 105.0

func _play(name: String) -> void:
	if enemy.anim.sprite_frames.has_animation(name):
		enemy.anim.play(name)
func _begin_warning(vp: Vector2) -> void:
	if enemy._id == "boss_snake":
		# The visible body owns snake contact; this footprint is warning only.
		_hazard(_target_x, 210.0 if pattern.attack == "dive" else 300.0, "snake_" + pattern.attack, pattern.duration + 0.9, 0.3, 0.0)
		return
	if pattern.attack in ["charge","brake","reverse"]:
		var h := Attack.new()
		h.boss = enemy
		# Paint the entire low bumper sweep, including its contact radius. The
		# endpoint can be clamped near an edge, so targeting alone is insufficient.
		var contact: float = CAR_CONTACT_X[pattern.attack] * enemy._sprite_sc
		var radius: float = 75.0 * enemy._sprite_sc
		var from_x := _car_outside(vp).x - _car_side * contact
		var to_x := _car_land.x - _car_side * contact
		var left := clampf(minf(from_x,to_x)-radius,0.0,vp.x)
		var right := clampf(maxf(from_x,to_x)+radius,0.0,vp.x)
		h.x = (left+right)*0.5
		h.width = right-left
		h.kind = "car_" + pattern.attack
		h.entry_side = _car_side
		var attack_duration: float = Pattern.CAR_DURATIONS[pattern.attack]
		h.warning = pattern.duration + attack_duration * 0.35
		h.active = attack_duration * 0.43
		h.damage = 0.0
		enemy.get_parent().add_child(h)
	elif pattern.attack in ["parts","dive"]:
		# Four separated lanes, one entirely empty corridor in both phases.
		var safe_lane := _car_serial % 4
		for lane in 4:
			if lane == safe_lane: continue
			_hazard(vp.x * (float(lane)+0.5)/4.0, minf(150.0,vp.x/7.0), "parts", pattern.duration + 0.8 + float(lane)*0.1, 0.2, enemy.damage)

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
func _fire_nut(p: Node2D) -> void:
	if p == null:
		return
	var b := Shot.instantiate()
	# Shoe hood nozzle (sprite measurement is documented in art manifest).
	var muzzle: Vector2 = EMIT_OFFSET * enemy.anim.scale.x
	if enemy.anim.flip_h:
		muzzle.x = -muzzle.x
	b.position = enemy.position + enemy.anim.position + muzzle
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
	return vp.x - (335.0 if enemy._id == "boss_fungus" else 235.0) * enemy._sprite_sc - Design.EDGE

func _contact_hits(p: Node2D, gy: float) -> bool:
	if enemy._id == "boss_fungus":
		return _car_contact_hits(p, gy)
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
