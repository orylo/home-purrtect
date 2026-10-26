extends RefCounted
## Shared paths for in-world actors, portraits and cinematic scenes.
const IDS := {"펄":"pearl", "맥스":"max", "비둘기":"dove", "치와와":"chihuahua", "펑거스":"fungus_car", "큰 뱀":"snake"}
const MOODS := {"neutral":0,"happy":1,"annoyed":2,"shy":3,"bless":4,"laugh":5}
static func texture(id: String, frame: int = 0) -> Texture2D:
	var path := "res://assets/act1/%s/%d.png" % [id,frame]
	return load(path) if ResourceLoader.exists(path) else null
static func portrait(id: String) -> Texture2D:
	if id not in ["pearl", "max"]:
		return null
	var head := AtlasTexture.new()
	head.atlas = texture(id)
	head.region = Rect2(150, 28, 240, 205) if id == "pearl" else Rect2(160, 20, 270, 195)
	return head
static func actor(id: String, height: float = 180.0, animation: String = "idle") -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = load("res://assets/act1/%s/%s_frames.tres" % [id,id])
	a.scale = Vector2.ONE * height/450.0
	a.offset = Vector2(0,-224)
	a.play(animation)
	return a
