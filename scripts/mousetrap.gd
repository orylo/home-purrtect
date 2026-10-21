extends Node2D
## One trap, one grounded target. Bosses receive the same three seconds.
const TEX := preload("res://assets/items/gadgets/mousetrap.png")
var life := 30.0
func _ready() -> void:
	add_to_group("traps")
	z_index = 28
func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0:
		queue_free()
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.dead and not e.is_air() and absf(e.global_position.x - global_position.x) < 90.0:
			e.apply_stun(3.0)
			Fx.burst("exclamation", global_position + Vector2(0,-50),0.4,45)
			queue_free()
			return
func _draw() -> void:
	draw_texture_rect(TEX, Rect2(-48,-48,96,48),false)
