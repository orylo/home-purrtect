extends Node2D
## Cosmetic only. Its clock is advanced by the boss, never by wall-clock timers.
signal cue_played(name: String)
var clock := 0.0
var heat_level := 0
var nozzle := Vector2.ZERO
var facing := -1.0
var edge_kind := ""
var entry_side := 1.0
var viewport_size := Vector2.ZERO
var ground_y := 0.0
var audio_paused := false
var _audio := {}
func _ready() -> void:
	z_index = 2
func play_cue(name: String) -> void:
	if not _audio.has(name):
		var player := AudioStreamPlayer.new()
		player.stream = Sfx._stream_for(name)
		player.volume_db = -13.0
		add_child(player)
		_audio[name] = player
	_audio[name].play()
	cue_played.emit(name)
func freeze(value: bool) -> void:
	audio_paused = value
	for player in _audio.values():
		player.stream_paused = value
func tick(delta: float) -> void:
	clock += delta
	queue_redraw()
func puff_count() -> int:
	return [0,2,3,5][clampi(heat_level,0,3)]
func _draw() -> void:
	# Steam rises outward from the bonnet, away from the driver's face.
	for i in puff_count():
		var u := fposmod(clock * (0.55 + heat_level*0.12) + float(i)/puff_count(),1.0)
		var center := nozzle + Vector2(facing*(10.0+u*30.0),-u*(34.0+heat_level*8.0))
		var radius := (4.0+heat_level*1.8)*(0.6+u*0.6)
		var alpha := sin(u*PI)*0.6
		draw_circle(center,radius+1.5,Color(Design.INK,alpha*0.6))
		draw_circle(center,radius,Color(Design.PAPER,alpha))
	if edge_kind.is_empty(): return
	var text: String = {"charge":"부릉! 돌진", "brake":"끼익! 급정거", "reverse":"삐! 후진"}.get(edge_kind,"")
	var width := 230.0
	var x := viewport_size.x-width-24.0 if entry_side > 0.0 else 24.0
	var origin := Vector2(x,ground_y-225.0)-global_position
	var rect := Rect2(origin,Vector2(width,48))
	draw_style_box(Design.card_box(Design.INK,3,8),rect)
	draw_string(Design.FONT,origin+Vector2(12,33),text,HORIZONTAL_ALIGNMENT_CENTER,width-24,26,Design.CHEESE)
