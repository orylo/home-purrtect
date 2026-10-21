extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	var script = load("res://scripts/boss_pattern.gd")
	if script == null:
		push_error("보스 패턴 모델 없음")
		quit(1)
		return
	for id in ["boss_fungus", "boss_snake"]:
		var p = script.new(id)
		var seen := {}
		var previous := ""
		var warned := false
		for frame in 60 * 150:
			p.step(1.0 / 60.0, 1.0 if frame < 3000 else 0.4)
			if p.state != previous:
				if p.state == "warn":
					warned = true
					check(p.duration >= 0.5, "모든 공격 예고는 0.5초 이상")
				if p.state == "attack":
					check(warned, "예고 없는 공격 금지")
					warned = false
					seen[p.attack] = true
				previous = p.state
			check(p.vulnerable() == (p.state in ["recover", "enter"]), "반격 구간에서만 피해 허용")
		check(p.phase == 2, "체력 50%에서 2페이즈")
		var expected := ["charge", "nuts", "oil", "parts"] if id == "boss_fungus" else ["bite", "tail", "venom", "dive", "coil"]
		for attack in expected:
			check(seen.has(attack), "%s 패턴 누락 %s" % [id,attack])
	print("BOSS PATTERNS ", "OK" if failures == 0 else "FAIL", " failures=",failures)
	quit(0 if failures == 0 else 1)
