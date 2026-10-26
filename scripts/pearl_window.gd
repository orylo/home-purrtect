extends Control
## Outside -> room -> upper-body actor -> projecting foreground sill.
const PLATE=preload("res://assets/act1/pearl/window/background.png")
const ROOT="res://assets/act1/pearl/window/"
var mood:="neutral"
var _texture:Texture2D
var _time:=0.0
var _speaking_until:=0.0
var _gesture_until:=0.0
var _sets:Dictionary={}
func _ready()->void:
	for group in ["idle","talk","gesture","moods"]:
		_sets[group]=[]
		for i in 6:_sets[group].append(load(ROOT+"%s_%d.png"%[group,i]))
	set_fig(Color.WHITE,mood)
func set_fig(_color:Color,expression:String)->void:
	mood=expression
	_gesture_until=_time+1.0 if expression in ["happy","bless"] else 0.0
	_update_texture()
	queue_redraw()
func speak()->void:_speaking_until=_time+2.0
func _process(delta:float)->void:
	_time+=delta;_update_texture();queue_redraw()
func _update_texture()->void:
	if _sets.is_empty():return
	var group:="idle"
	var index:=0
	if _time<_gesture_until:
		group="gesture";index=mini(int((_time-(_gesture_until-1.0))*6),5)
	elif mood!="neutral":
		group="moods";index=int({"happy":1,"annoyed":2,"shy":3,"seated":3,"bless":4,"laugh":5}.get(mood,0))
	else:
		group="talk" if _time<_speaking_until else "idle"
		index=int(_time*(8.0 if group=="talk" else 5.0))%6
	_texture=_sets[group][index]
func plate_rect()->Rect2:
	return Rect2(Vector2.ZERO,size)
func _draw()->void:
	# Measured scenic crop preserves architecture aspect at the 1560x456 stage.
	var crop_w:=minf(PLATE.get_width(),560.0*size.x/size.y)
	var source:=Rect2((PLATE.get_width()-crop_w)*0.5,70,crop_w,560)
	draw_texture_rect_region(PLATE,plate_rect(),source)
	if _texture==null:return
	var h:=size.y*0.88
	var r:=Rect2(size.x*0.5-h*0.5,size.y*0.078,h,h)
	draw_texture_rect(_texture,r,false)
	# Painted sill starts at source y575, in front of lower torso and hands.
	var y:=(575.0-source.position.y)/source.size.y
	var dst:=Rect2(0,size.y*y,size.x,size.y*(1.0-y))
	var front:=Rect2(source.position.x,575,source.size.x,source.end.y-575)
	draw_texture_rect_region(PLATE,dst,front)
