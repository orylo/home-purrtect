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
const FIRST := {"boss_fungus": ["charge", "nuts"], "boss_snake": ["bite", "tail", "dive"]}
const SECOND := {"boss_fungus": ["charge", "oil", "nuts", "parts"], "boss_snake": ["bite", "dive", "tail"]}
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
			if id == "boss_snake" and state == "enter":
				state = "retreat"
				duration = 1.0
				return true
			var attacks: Array = SECOND[id] if phase == 2 else FIRST[id]
			attack = attacks[_index % attacks.size()]
			_index += 1
			state = "warn"
			duration = (1.15 if phase == 1 else 0.95) if id == "boss_snake" else (0.8 if phase == 1 else 0.65)
		"warn":
			state = "attack"
			duration = 1.3 if attack in ["charge", "bite", "tail"] else 1.6
			if phase == 2 and attack in ["charge", "bite"]:
				duration = 3.2
			if id == "boss_snake":
				duration = 1.8
		"attack":
			state = "recover"
			duration = 4.0
		"recover":
			state = "retreat"
			duration = 1.0 if id == "boss_snake" else 0.5
	return true
