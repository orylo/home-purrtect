extends RefCounted
## Deterministic boss clock. No scene, input, random, or save dependencies.
var id: String
var phase := 1
var state := "enter"
var attack := ""
var elapsed := 0.0
var duration := 1.0
var serial := 0
var _index := 0
var car_heat := 0
var overheated := false
const CAR_DURATIONS := {"charge":2.0,"reverse":2.2,"brake":2.4,"nuts":2.4,"parts":1.6}
const FIRST := {"boss_fungus": ["charge", "nuts", "brake", "reverse", "parts"], "boss_snake": ["bite", "tail", "dive"]}
const SECOND := {"boss_fungus": ["reverse", "parts", "charge", "nuts", "brake", "nuts"], "boss_snake": ["bite", "dive", "tail"]}
func _init(boss_id: String) -> void:
	id = boss_id
func vulnerable() -> bool:
	return state in ["enter", "recover"]
func progress() -> float:
	return clampf(elapsed / duration, 0.0, 1.0)
func step(delta: float, health_ratio: float) -> bool:
	phase = 2 if health_ratio <= 0.5 else 1
	elapsed += delta
	if elapsed < duration:
		return false
	elapsed = 0.0
	serial += 1
	match state:
		"enter", "retreat":
			if state == "enter":
				state = "retreat"
				duration = 1.0
				return true
			var attacks: Array = SECOND[id] if phase == 2 else FIRST[id]
			attack = attacks[_index % attacks.size()]
			_index += 1
			state = "warn"
			duration = (1.15 if phase == 1 else 0.95) if id == "boss_snake" else (1.2 if phase == 1 else 1.05)
		"warn":
			if id == "boss_fungus":
				car_heat += 1
				overheated = false
			state = "attack"
			duration = 1.3 if attack in ["charge", "bite", "tail"] else 1.6
			if phase == 2 and attack in ["charge", "bite"]:
				duration = 3.2
			if id == "boss_snake":
				duration = 1.8
			else:
				duration = CAR_DURATIONS.get(attack, 2.0)
		"attack":
			state = "recover"
			duration = 4.0
			if id == "boss_fungus" and car_heat >= 3:
				overheated = true
				car_heat = 0
				duration = 6.0
		"recover":
			state = "retreat"
			duration = 1.0
	return true
