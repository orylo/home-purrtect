extends Node
const FONT := preload("res://assets/fonts/SBAggro-Medium.ttf")
## 컷씬 화자(voice) → 대화창 이름·실제 NPC 초상화.
const CUT_VOICE_NAME := {"pearl":"펄","max":"맥스","dove":"비둘기","chihuahua":"치와와","gold":"골드 영감","fungus":"펑거스"}

## 다중 페이지 그림극 - 각 페이지 = {"img": 그림 설명, "line": 대사}. 탭으로 넘김.
##   voice = NPC 재잘 보이스 프로필("pearl"/"max"/""=무음). 화자가 한 명일 때 전 페이지 동일.
var _cut_skip := false

func play(pages: Array, voice: String = "") -> void:
	_cut_skip = false
	for i in pages.size():
		if _cut_skip:
			break
		var p: Dictionary = pages[i]
		# sys = 화자 아닌 줄(시스템 알림·내레이션 통합) → 초상화/이름표 없음·가운데 정렬·시스템 음색.
		var is_sys: bool = bool(p.get("sys", false))
		var pv: String = "system" if is_sys else String(p.get("voice", voice))   # 페이지별 voice(예: 게임오버 골드) > 컷씬 기본 voice
		await _cut_page(String(p.get("img", "")), String(p.get("line", "")), i + 1, pages.size(), pv, is_sys)


## 한 페이지: 같은 세계의 배경과 배우, 공용 대화창, 페이지수, 건너뛰기.
func _cut_page(img: String, line: String, idx: int, total: int, voice: String = "", sys: bool = false) -> void:
	var speakers := {"펄":"pearl","맥스":"max","비둘기":"dove","치와와":"chihuahua","골드":"gold","펑거스":"fungus"}
	if not sys and ":" in line:
		var parts := line.split(":",true,1)
		voice = String(speakers.get(parts[0].strip_edges(),voice))
		line = parts[1].strip_edges()
	line = Design.sentence_breaks(line)   # 대체로 한 줄에 한 문장(한글)
	var vp := get_viewport().get_visible_rect().size
	var layer := CanvasLayer.new()
	layer.layer = 80
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.95)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var board := preload("res://scripts/cinematic_board.gd").new()
	layer.add_child(board)
	board.size = vp
	board.setup(img,idx)
	# 페이지 카운터(우상단)
	var pc := Label.new()
	pc.add_theme_font_override("font", FONT)
	pc.add_theme_font_size_override("font_size", 20)
	pc.add_theme_color_override("font_color", Color("D4912A"))
	pc.text = "%d / %d" % [idx, total]
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pc.size = Vector2(120.0, 26.0)
	pc.position = Vector2(vp.x - 150.0, 28.0)
	layer.add_child(pc)
	# -- 대화창 = 공용 DialoguePanel -- ★대사 있을 때만(무대사 장면은 대화창 미노출).
	#   sys=시스템 알림: 초상화·이름표 없이 박스 전체폭 가운데 정렬(화자 대사와 분리).
	var tlbl: Label = null
	if line != "":
		var portrait: Texture2D = null
		if not sys:
			portrait = preload("res://scripts/act1_art.gd").portrait(voice)
		var dp := DialoguePanel.build(layer, vp, portrait)
		dp["name_lbl"].text = "" if sys else String(CUT_VOICE_NAME.get(voice, ""))
		dp["text_lbl"].text = line
		tlbl = dp["text_lbl"]
		if sys:
			var sbox: Control = dp["box"]
			tlbl.position = Vector2(24.0, 18.0)
			tlbl.size = Vector2(sbox.size.x - 48.0, sbox.size.y - 64.0)
			tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 탭(전체) - 타이핑 중이면 스킵, 아니면 다음
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(tap)
	var typing := [false]
	var done := [false]
	tap.pressed.connect(func() -> void:
		if typing[0]:
			typing[0] = false          # 타이핑 중 탭 = 스킵(전체표시)
		else:
			done[0] = true)            # 그 외 탭 = 다음 페이지
	var skip := Design.button("건너뛰기", "secondary", Design.FS_BODY)
	skip.position = Vector2(24,24)
	skip.size = Vector2(180,52)
	skip.pressed.connect(func(): _cut_skip = true; typing[0] = false; done[0] = true)
	layer.add_child(skip)
	# 보이스 있으면 한 글자씩 표시 + 재잘 블립(대화창 있을 때만)
	if tlbl != null and voice != "" and VoiceBlip.VOICE_PROFILES.has(voice) and line != "":
		typing[0] = true
		VoiceBlip.reset(voice)
		tlbl.visible_characters = 0
		var n := line.length()
		var dt := VoiceBlip.char_sec(voice)
		var k := 0
		while k < n and typing[0]:
			tlbl.visible_characters = k + 1
			VoiceBlip.blip(voice, line[k], k, n)
			k += 1
			await get_tree().create_timer(dt, true).timeout
		tlbl.visible_characters = -1
		typing[0] = false
	while not done[0]:
		await get_tree().process_frame
	layer.queue_free()
