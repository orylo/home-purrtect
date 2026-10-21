extends Node2D
## Fixed four-second floor zone. Only grounded enemies currently inside receive the short refresh.
var width := 500.0
var life := 4.0
var factor := 0.4
var _age := 0.0
var _refresh := 0.0
func _ready() -> void:
	add_to_group("skill_wax")
	z_index = 5
func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.2
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_dead() or enemy._air:
				continue
			var dx: float = enemy.global_position.x - global_position.x
			if dx >= 0.0 and dx <= width:
				enemy.apply_slow(minf(0.25, life-_age), factor)
	queue_redraw()
func _draw() -> void:
	var fade := minf(1.0,(life-_age)*4)
	var body := PackedVector2Array([Vector2(0,-3),Vector2(24,-18),Vector2(width-24,-18),Vector2(width,-3),Vector2(width-18,8),Vector2(18,8)])
	draw_colored_polygon(body,Color(Design.TEAL,0.65*fade))
	body.append(body[0]); draw_polyline(body,Color(Design.INK,fade),4,true)
	for i in range(24,int(width)-16,64):
		var yy := -7+sin(_age*3+i)*2
		draw_line(Vector2(i,yy),Vector2(i+28,yy-3),Color(Design.PAPER,fade),3,true)
