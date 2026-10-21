extends Node2D
## Telegraph and damage share the exact same floor footprint.
var boss: Node2D
var x := 0.0
var width := 130.0
var warning := 0.8
var active := 0.32
var damage := 10.0
var kind := "parts"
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
	if _time >= impact and not _hit:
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
	elif kind == "parts":
		var t := clampf((_time - warning) / 0.15, 0.0, 1.0)
		var py := lerpf(-180.0, gy - 70.0, t)
		draw_rect(Rect2(x - 32, py, 64, 60), Design.PAPER_DEEP)
		draw_rect(Rect2(x - 32, py, 64, 60), Design.INK, false, 6)
		draw_circle(Vector2(x, py + 30), 12, Design.INK)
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
		draw_line(Vector2(x-width*0.5,gy-40), Vector2(x+width*0.5,gy-40), Design.GREEN, 35)
