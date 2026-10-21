extends Control
## Layered picture theatre: existing world art and the same production sprites.
## Stage-specific poses and props replace development-only picture descriptions.
const Art := preload("res://scripts/act1_art.gd")
const HOME := preload("res://assets/backgrounds/home_bg.png")
const GARDEN := preload("res://assets/backgrounds/stage1_wall.jpg")
var description := ""
var page := 0
var kind := "sheriff"
var _time := 0.0
var _cheese: Texture2D
var _friend: Texture2D
var _bounds := {}
var _friend_frames: SpriteFrames
var _friend_animation := "idle"
func setup(text: String, index: int) -> void:
	description = text
	page = index
	if "펄" in text or "창가" in text or "창틀" in text or "반한" in text:
		kind = "pearl"
	elif "맥스" in text or "성냥" in text or "수레" in text or "장비를 꺼내" in text or "골목" in text or "손가락" in text or "목소리" in text:
		kind = "max"
	elif "비둘기" in text or "다친 다리" in text or "다리를" in text:
		kind = "dove"
	elif "치와와" in text or "케이지" in text or "씩씩" in text or "콧방귀" in text:
		kind = "chihuahua"
	elif "문밖" in text or "전보" in text or "닫힌 문" in text:
		kind = "gameover"
	elif "구두차" in text or "그을린" in text:
		kind = "fungus_car"
	elif "큰 뱀" in text or "풀숲" in text:
		kind = "snake"
	elif "신문" in text or "1막" in text:
		kind = "finale"
	var cheese_frame := 0
	if kind == "sheriff":
		cheese_frame = 3 if page>=3 else 1
	elif kind == "pearl":
		cheese_frame = 2 if "조약돌" in text or "반한" in text else 0
	elif kind == "finale":
		cheese_frame = 4
	elif kind in ["fungus_car","snake"]:
		cheese_frame = 5
	elif kind == "gameover":
		cheese_frame = 1
	_cheese = Art.texture("cheese_cut",cheese_frame)
	var frame := 0
	if kind == "pearl":
		frame = 1 if "활짝" in text else (3 if "조약돌" in text or "고고" in text else (4 if "손을" in text else 0))
	elif kind == "max":
		frame = 4 if "수레" in text or "장비" in text else (3 if page%2==0 else 0)
	elif kind in ["fungus_car","snake"]:
		frame = 4
	if kind in ["pearl","max","dove","chihuahua","fungus_car","snake"]:
		_friend = Art.texture(kind,frame)
		if kind in ["pearl","max"]:
			_friend_frames = load("res://assets/act1/%s/%s_frames.tres" % [kind,kind])
			_friend_animation = "gesture" if frame in [1,4] else "talk"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(delta: float) -> void:
	_time += delta
	if _friend_frames != null:
		var count := _friend_frames.get_frame_count(_friend_animation)
		var frame := int(_time*_friend_frames.get_animation_speed(_friend_animation))
		if _friend_animation == "gesture":
			# One presentation, then settle into a breathing loop.
			if frame >= count:
				_friend_animation = "idle"
				frame = 0
		_friend = _friend_frames.get_frame_texture(_friend_animation,frame%_friend_frames.get_frame_count(_friend_animation))
	queue_redraw()
func _cover(tex: Texture2D) -> void:
	var sc := maxf(size.x/tex.get_width(),size.y/tex.get_height())
	var wh := tex.get_size()*sc
	draw_texture_rect(tex,Rect2((size-wh)*0.5,wh),false)
func _sprite(tex: Texture2D, foot: Vector2, height: float, flip: bool = false) -> void:
	if tex == null:
		return
	if "/animation/" in tex.resource_path:
		var sc := height/450.0
		draw_texture_rect(tex,Rect2(foot-Vector2(256,480)*sc,Vector2(512,512)*sc),false)
		return
	if not _bounds.has(tex):
		var source := tex.get_image()
		_bounds[tex] = source.get_used_rect()
	var region: Rect2 = _bounds[tex]
	var wh := region.size * (height/maxf(region.size.y,1.0))
	var pos := foot - Vector2(wh.x*0.5,wh.y)
	draw_set_transform(foot,0,Vector2(1,0.22))
	draw_circle(Vector2.ZERO,wh.x*0.30,Color(Design.INK,0.25))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(tex,Rect2(pos,wh),region)
func _draw() -> void:
	_cover(HOME if kind in ["sheriff","gameover"] else GARDEN)
	draw_rect(Rect2(Vector2.ZERO,size),Color(Design.INK,0.16))
	var gy := size.y*0.98
	var bounce := sin(_time*2.0)*3.0
	if kind == "finale":
		var paper := Rect2(size.x*0.2,size.y*0.08,size.x*0.6,size.y*0.63)
		draw_rect(paper,Design.PAPER)
		draw_rect(paper,Design.INK,false,8)
		draw_string(Design.FONT_TITLE,Vector2(size.x*0.27,size.y*0.22),"저택을 지킨 작은 보안관!",HORIZONTAL_ALIGNMENT_LEFT,-1,42,Design.INK)
		_sprite(_cheese,Vector2(size.x*0.5,gy),size.y*0.48)
		return
	_sprite(_cheese,Vector2(size.x*0.35,gy+bounce),size.y*0.62)
	if _friend != null:
		var h := size.y*(0.64 if kind in ["pearl","max"] else 0.48)
		if kind in ["fungus_car","snake"]:
			h = size.y*0.68
		_sprite(_friend,Vector2(size.x*0.67,gy-bounce),h)
	if kind == "max":
		_max_props()
	if kind == "sheriff" and page<3:
		var crate := Rect2(size.x*0.52,gy-120,size.x*0.16,120)
		draw_rect(crate,Design.CHEESE_DEEP)
		draw_rect(crate,Design.INK,false,6)
		for i in 3:
			draw_line(crate.position+Vector2(0,i*40),crate.position+Vector2(crate.size.x,i*40),Design.INK,4)
		if page>=2:
			draw_star(crate.get_center()-Vector2(0,120),45,Design.CHEESE)
	if kind == "gameover":
		draw_rect(Rect2(Vector2.ZERO,size),Color(Design.BLUE,0.25))
		for i in 38:
			var px := fmod(i*97.0,size.x)
			var py := fmod(i*43.0+_time*400,size.y)
			draw_line(Vector2(px,py),Vector2(px-12,py+32),Color(Design.PAPER,0.35),2)
		if page==2:
			var note := Rect2(size.x*0.52,size.y*0.15,size.x*0.28,size.y*0.36)
			draw_rect(note,Design.PAPER)
			draw_rect(note,Design.INK,false,6)
			draw_string(Design.FONT_TITLE,note.position+Vector2(28,65),"FROM: G",HORIZONTAL_ALIGNMENT_LEFT,-1,32,Design.INK)
func draw_star(c: Vector2, r: float, col: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var a := -PI/2 + i*PI/5
		points.append(c+Vector2(cos(a),sin(a))*r*(1.0 if i%2==0 else 0.45))
	draw_colored_polygon(points,col)
	points.append(points[0])
	draw_polyline(points,Design.INK,5,true)

# Unlock props stay above the dialogue panel: show what the merchant is introducing.
func _max_props() -> void:
	var center := Vector2(size.x*0.50,size.y*0.40+sin(_time*2)*3)
	if "수첩" in description:
		var count := 3 if "셋" in description else (2 if "두 권" in description else 1)
		for i in count:
			var rect := Rect2(center+Vector2((i-(count-1)*0.5)*64-48,-64),Vector2(96,128))
			draw_rect(rect,Design.PAPER_DEEP)
			draw_rect(rect,Design.INK,false,5)
			draw_line(rect.position+Vector2(12,0),rect.position+Vector2(12,128),Design.INK,4)
			draw_star(rect.get_center(),22,Design.CHEESE)
	if "쥐덫" in description or "소모품" in description:
		var tex := preload("res://assets/items/gadgets/mousetrap.png") if "쥐덫" in description else preload("res://assets/items/food/milk.png")
		draw_texture_rect(tex,Rect2(center-Vector2(56,56),Vector2(112,112)),false)
	if "전리품" in description or "장비와 재료" in description:
		var icon := preload("res://assets/items/loot/button.png")
		draw_texture_rect(icon,Rect2(center-Vector2(36,36),Vector2(72,72)),false)
		draw_star(center+Vector2(76,-20),36,Design.CHEESE)
