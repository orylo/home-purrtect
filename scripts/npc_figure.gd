extends Control
## Shared production NPC sprites; speech screens keep the same identity as combat.
const Art := preload("res://scripts/act1_art.gd")
var character := "pearl"
var mood := "neutral"
var _texture: Texture2D
var _time := 0.0
var _frames: SpriteFrames
var _speaking_until := 0.0
var _gesture_until := 0.0
func speak() -> void:
	_speaking_until = _time + 2.0
func set_fig(_color: Color, expression: String) -> void:
	mood = expression
	_frames = load("res://assets/act1/%s/%s_frames.tres" % [character,character])
	_gesture_until = _time + 1.2 if expression in ["happy","bless","laugh"] else 0.0
	_texture = Art.texture(character,int(Art.MOODS.get(mood,0)))
	queue_redraw()
func _process(delta: float) -> void:
	_time += delta
	if _frames != null:
		var animation := "gesture" if _time < _gesture_until else (mood if mood != "neutral" else ("talk" if _time < _speaking_until else "idle"))
		var fps := _frames.get_animation_speed(animation)
		var count := _frames.get_frame_count(animation)
		var elapsed := _time - (_gesture_until-1.2) if animation == "gesture" else _time
		var frame := mini(int(elapsed*fps),count-1) if animation == "gesture" else int(elapsed*fps)%count
		_texture = _frames.get_frame_texture(animation,frame)
	queue_redraw()
func _draw() -> void:
	if _texture == null:
		return
	if character == "pearl":
		var window := Rect2(size.x*0.25,24,size.x*0.5,size.y-24)
		draw_rect(window,Design.TEAL.darkened(0.5))
		draw_rect(window,Design.PAPER_DEEP,false,16)
		draw_rect(Rect2(window.position.x-20,size.y-6,window.size.x+40,20),Design.PAPER)
		draw_line(Vector2(window.position.x-20,size.y+14),Vector2(window.end.x+20,size.y+14),Design.INK,5)
	var h := size.y*1.07
	var r := Rect2((size.x-h)*0.5,0.0,h,h)
	draw_texture_rect(_texture,r,false)
