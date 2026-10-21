extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g = root.get_node("GameState")
	g.mode = "dev"
	g.reset_progress()
	g.coins = 10000
	check(not g.can_buy_companion("dove"), "비둘기 만남 전 구매 차단")
	check(not g.can_buy_companion("chihuahua"), "치와와 만남 전 구매 차단")
	g.stage_minor = 14
	g.cleared_stages = [13]
	check(g.can_buy_companion("dove"), "비둘기 구출 뒤 구매 가능")
	check(not g.can_buy_companion("chihuahua"), "치와와 아직 잠금")
	g.owned_grades = {"base": [1], "sheriff": [2]}
	g._check_stage_unlocks()
	check(g.owned_grades["sheriff"] == [2], "합성 소모된 보안관 1등급 재지급 금지")
	g.stage_minor = 20
	g.cleared_stages = range(1,21)
	g.advance_stage()
	check(g.stage_minor == 20, "1-20 뒤 1-21 생성 금지")
	check(g.has_method("act1_complete") and g.call("act1_complete"), "1막 클리어 판정")
	g.begin_replay(3)
	g.finish_replay()
	check(g.stage_minor == 20, "완결 후 재도전 복귀")
	check(g.SAVE_PATH.contains("smoke"), "테스트는 실제 세이브와 격리")
	g.owned_grades = {"base": [1], "sheriff": [2]}
	g.selected_job = "sheriff"
	g.equipped_grade = 1
	g.begin_replay(3)
	g.save_game()
	g.reset_progress()
	g.load_game()
	check(g.stage_minor == 20, "재도전 중 저장도 본편 진행 보존")
	check(g.equipped_grade == 2, "보유하지 않은 장비 등급 로드 보정")
	check(g.owned_grades["sheriff"] == [2], "저장 왕복 뒤 소모 장비 복제 금지")
	g.reset_progress()
	g.stage_minor = 20
	g.cleared_stages = [20]
	var reward: int = g.award_stage_clear(3)
	check(reward == 0, "완결 보상 중복 지급 금지")
	check(g.stage_stars.is_empty(), "새 게임은 이전 별점 초기화")
	g.stage_minor = 10
	g.cleared_stages = []
	g.owned_grades = {"base":[1],"sheriff":[1]}
	g.coins = 10000
	g.materials = {"fur_black":20,"button":10,"safety_pin":10}
	check(not g.can_craft_grade("sheriff"), "2등급 장비는 1-19 뒤 해금")
	g.stage_minor = 20
	check(g.can_craft_grade("sheriff"), "1-19 뒤 2등급 제작")
	g.craft_grade("sheriff")
	check(not g.can_craft_grade("sheriff"), "1막에서 3등급 이상 제작 금지")
	g.materials={"gem_pebble":1}
	g.pearl_favor=0
	check(g.has_method("claim_pearl_intro"), "펄 첫 만남 선물의 실제 처리")
	if g.has_method("claim_pearl_intro"):
		g.call("claim_pearl_intro")
		g.call("claim_pearl_intro")
		check(g.mat_count("gem_pebble")==0 and g.pearl_favor==1,"첫 만남 선물은 돌 1개와 호감 1만 한 번 처리")
	print("ACT1 STATE ", "OK" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
