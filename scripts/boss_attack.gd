extends Node2D
## Telegraph and damage share the exact same floor footprint.
var boss: Node2D
var x := 0.0
var width := 130.0
var warning := 0.8
var active := 0.32
var damage := 10.0
var kind := "parts"
var entry_side := 1.0
var _time := 0.0
var _hit := false
func _ready() -> void:
	add_to_group("boss_attacks")
	z_index = 32
func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.dead:
		queue_free()
		return
	if boss._stun_timer > 0.0:
		return
	if boss._eslow_timer > 0.0:
		delta *= boss._eslow_factor
	_time += delta
	queue_redraw()
	var impact := warning + (0.15 if kind == "parts" else (0.18 if kind == "dive" else 0.0))
	if _time >= impact and not _hit and not kind.begins_with("snake_") and not kind.begins_with("car_"):
		var p := get_tree().get_first_node_in_group("player")
		if p != null and absf(p.global_position.x - x) < width * 0.5:
			var jump_height: float = Layout.ground_y() - p.global_position.y
			if jump_height < (115.0 if kind in ["tail", "oil", "coil"] else 500.0):
				_hit = true
				p.take_damage(damage)
				if kind in ["oil", "venom"] and p.has_method("apply_status"):
					p.apply_status("slow" if kind == "oil" else "poison")
	if _time >= impact + active:
		queue_free()
func _draw() -> void:
	var gy := Layout.ground_y()
	if (kind.begins_with("snake_") or kind.begins_with("car_")) and _time < warning:
		var edge := get_viewport_rect().size.x - 64.0 if entry_side > 0.0 else 64.0
		var dir := -entry_side
		var cy := gy - 160.0
		var pts := PackedVector2Array([Vector2(edge+dir*30,cy),Vector2(edge-dir*18,cy-26),Vector2(edge-dir*18,cy+26)])
		if kind == "snake_dive":
			pts = PackedVector2Array([Vector2(x,280),Vector2(x-26,232),Vector2(x+26,232)])
		draw_colored_polygon(pts,Design.RED)
		draw_polyline(PackedVector2Array([pts[0],pts[1],pts[2],pts[0]]),Design.INK,4,true)
	var live := _time >= warning
	var col: Color = Design.RED if live else Design.CHEESE
	var r := Rect2(x - width * 0.5, gy - 16.0, width, 18.0)
	draw_rect(r, Color(col, 0.5))
	draw_rect(r, Design.INK, false, 3.0)
	for i in range(0, int(width), 24):
		var px := x - width * 0.5 + i
		draw_line(Vector2(px, gy - 16), Vector2(px + 16, gy), Design.INK, 3.0)
	if not live:
		draw_string(Design.FONT, Vector2(x - 24, gy - 36), "!", HORIZONTAL_ALIGNMENT_CENTER, 48, 40, col)
	elif kind.begins_with("snake_") or kind.begins_with("car_"):
		# The animated boss body provides the strike, never a second phantom snake.
		return
	elif kind == "parts":
		var t := clampf((_time - warning) / 0.15, 0.0, 1.0)
		var py := lerpf(-180.0, gy - 70.0, t)
		# Tumbling spare wheel: teeth, thick rubber rim and a metal hub.
		draw_set_transform(Vector2(x, py + 30), (_time - warning) * 15.0)
		for i in 8:
			var a := TAU * i / 8.0
			draw_set_transform(Vector2(x, py + 30), a + (_time - warning) * 15.0)
			draw_rect(Rect2(-10,-43,20,26), Design.INK)
		draw_set_transform(Vector2(x, py + 30))
		draw_circle(Vector2.ZERO, 36, Design.INK)
		draw_circle(Vector2.ZERO, 26, Design.PAPER_DEEP)
		draw_arc(Vector2.ZERO, 26, 0, TAU, 24, Design.INK, 4, true)
		draw_circle(Vector2.ZERO, 11, Design.INK)
		for i in 4:
			draw_circle(Vector2.from_angle(TAU*i/4.0 + _time*15.0)*19, 4, Design.INK)
		draw_set_transform(Vector2.ZERO)
		if t >= 1.0:
			_draw_impact(gy)
	elif kind == "dive":
		var py := lerpf(-240.0,gy-110.0,clampf((_time-warning)/0.18,0,1))
		draw_set_transform(Vector2(x,py),-PI/2)
		draw_texture_rect(preload("res://assets/act1/snake/2.png"),Rect2(-160,-160,320,320),false)
		draw_set_transform(Vector2.ZERO)
	elif kind in ["oil", "venom"]:
		draw_set_transform(Vector2(x, gy - 12), 0, Vector2(1,0.2))
		draw_circle(Vector2.ZERO, width * 0.5, Design.INK if kind == "oil" else Design.GREEN)
		draw_set_transform(Vector2.ZERO)
	else:
		_draw_serpent(gy)

func _draw_impact(gy: float) -> void:
	for i in 7:
		var a := PI + PI * float(i) / 6.0
		var from := Vector2(x,gy-12) + Vector2.from_angle(a)*38
		draw_line(from, from + Vector2.from_angle(a)*24, Design.INK, 7, true)
		draw_line(from, from + Vector2.from_angle(a)*24, Design.CHEESE, 3, true)

func _draw_serpent(gy: float) -> void:
	# A continuous outlined taper with belly plates and scales, matching the snake art.
	var points := PackedVector2Array()
	var count := 20
	var rise := 18.0 if kind == "tail" else 28.0
	for i in count + 1:
		var u := float(i) / count
		points.append(Vector2(x - width*0.5 + width*u, gy - 38.0 - sin(u*PI)*rise))
	draw_polyline(points, Design.INK, 48, true)
	draw_polyline(points, Design.GREEN.darkened(0.12), 38, true)
	for i in range(1,count,2):
		var pt := points[i]
		draw_circle(pt + Vector2(0,-6), 9, Design.INK)
		draw_circle(pt + Vector2(1,-7), 6, Design.CHEESE_DEEP)
		draw_line(pt + Vector2(-7,10),pt + Vector2(7,10),Design.PAPER_DEEP,8,true)
	# Pointed tail tip rather than a blunt debug line.
	var tip := points[0]
	draw_colored_polygon(PackedVector2Array([tip+Vector2(-20,12),tip+Vector2(25,-21),tip+Vector2(25,21)]),Design.INK)
	draw_colored_polygon(PackedVector2Array([tip+Vector2(-10,9),tip+Vector2(22,-13),tip+Vector2(22,13)]),Design.GREEN)
