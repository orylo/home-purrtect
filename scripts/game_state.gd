extends Node
## 게임 전역 상태 (오토로드 "GameState") - 씬이 바뀌어도 유지.
## Persistent Act 1 progression, equipment, inventory and event state.

signal enemy_killed   # 적 처치 시(스테이지 이벤트 트리거용). enemy._die에서 emit.

## 빌드 버전 - 시작/선택 화면에 "X.Y.Z ver." 로 표시. 의미체계(CLAUDE.md "버전 체계" 참조):
##   X(메이저): 출시·대폭 변경급 / Y(마이너): 장기 큰 이벤트·막 완성 단위(0.1.0=1막 완전 완성)
##   Z(패치): 자잘한 모든 업데이트마다 +1, 99에서 안 넘어가고 100으로 계속(0.0.99 → 0.0.100).
##   1.0.0 = 3막까지 완성 첫 정식 출시.
const BUILD := "0.0.201"


## 코드로 직접 그리는 텍스트(데미지 숫자·WASD 등)도 서울알림체를 쓰도록 전역 기본 폰트 지정
func _ready() -> void:
	var f := load("res://assets/fonts/SBAggro-Medium.ttf")
	if f:
		ThemeDB.fallback_font = f
	# ★언어: 지금은 한국어 고정(영어기기에서도 안 튀게). 추후 언어분기 시 set_language()로 전환.
	#   번역 파이프라인은 깔려있음(assets/i18n/ui.csv → tr()). docs/지침_로컬라이즈.md 참조.
	TranslationServer.set_locale(language)
	# 부팅 시 진행 복원(세이브 있으면) - 시작화면이 코인·프롤로그본여부 등 올바른 상태를 갖도록.
	if AUTOSAVE:
		load_game()   # 파일 없으면 무동작


## 현재 언어(로케일 코드). 지금은 "ko" 고정. 추후 설정 UI/세이브와 연결.
var language: String = "ko"

## 언어 전환(미래 언어분기용). 호출 즉시 모든 tr() 텍스트가 바뀜. (라벨 갱신은 화면 재진입 또는 갱신 필요할 수 있음)
func set_language(code: String) -> void:
	language = code
	TranslationServer.set_locale(code)

## --- 개발 게이트 ---  출시 빌드 만들 때 false 또는 OS.has_feature("dev")로 교체
const DEV := true
func is_dev() -> bool:
	return DEV and OS.is_debug_build()

## 진행 자동 저장/이어하기 - 플레이어 모드 진행을 user://save.json에 저장(개발자 모드는 저장 안 함).
##   true = 새로고침·재방문해도 이어하기. (개발자 모드 테스트는 항상 개발자 메뉴로 설정해 진입)
const AUTOSAVE := true

## --- 이번 판 런 설정 (게임 본체가 이것만 읽어 실행) ---
var mode: String = "player"        # "player" | "dev"
var sandbox: bool = false           # 테스트 스테이지(자동 웨이브 없음 - 디버그로 직접 스폰)
var difficulty: float = 1.0        # 적 스탯 배율 M (시스템밸런스 §3)
var cheats := {"godmode": false, "enemy_oneshot": false, "enemy_count_mult": 1.0}
var coins: int = 0                 # 재화(상점 시스템 때 사용)
var bgm_enabled: bool = true       # 배경음악 켜짐(홈 [설정] 토글, Music 오토로드가 읽음)
var voice_enabled: bool = true     # NPC 재잘거림 보이스 켜짐(VoiceBlip이 읽음, 사운드 옵션)
var story_rewards_claimed: Array = []
var act1_ending_seen := false
var prologue_seen: bool = false    # 프롤로그 컷씬 봤는지(다시보기/기록용 - 자동재생 게이트는 아님)
var prologue_return: String = "start"  # 프롤로그 끝난 뒤 갈 곳(임시·비저장): 새 게임=「home」 / 다시보기=「start」
var coachmark_seen: Array = []     # 홈 코치마크 본 항목 id 목록(1회성, 예: "prep"/"pearl"/"max")
var stage_stars: Dictionary = {}   # 별 최고기록 {"1-1": best_star(1~3)} - 재도전으로 max 갱신
var allstar_claimed: Array = []    # 구간 올스타 보상 1회 지급 플래그(act1_1_10/act1_11_20/act1_full)
var replaying: bool = false        # (임시·비저장) 스테이지 맵 [재도전] 파밍 중 - true면 클리어해도 진행 안 올리고 맵 복귀

## --- 등급 배율 (시스템밸런스 §2.2) - hp/원거리/근거리에 곱함 ---
## ★합성 승급 모델(2026-06-04): 다음 등급 = 직전 등급 장비 + 재료(+코인). 합성 시 직전 등급 소모(등급당 0/1개).
##   배율은 "장착된 등급"(equipped_grade) 기준. (자산관리 §2 / 시스템밸런스 §2.2)
const LV_MULT := [1.0, 1.5, 2.2, 3.2, 4.5]
func level_mult() -> float:
	return LV_MULT[clampi(equipped_grade - 1, 0, 4)]

## --- 등급 합성 승급 (시스템밸런스 §5.2-C/§2.2) ---
## 코인 비용: 2등급 1,000 / 3 2,500 / 4 5,000 / 5 10,000 (index = 만들 등급 - 2)
const GRADE_UNLOCK_STAGE := 19
const GRADE_COST := [1000, 2500, 5000, 10000]
## 2등급 승급 재료(자산관리 §2.5 / 시스템밸런스 §5.2-B). 3~5등급 재료는 2막 TBD(현재 코인만).
const GRADE_CRAFT := {
	"sheriff": {2: {"fur_black": 10, "button": 3, "safety_pin": 2}},
	"maid":    {2: {"fur_black": 10, "sack": 3, "thread_spool": 2}},
	"jazz":    {2: {"fur_black": 10, "wheel": 3, "nail": 2}},
}

## job이 보유한 최고 등급(없으면 0)
func top_grade(job: String) -> int:
	var a: Array = owned_grades.get(job, [])
	return (a as Array).max() if a.size() > 0 else 0

## 화면 표시용 등급(장착직업=장착등급 / 그 외=보유 최고, 없으면 1)
func display_grade(job: String) -> int:
	if job == selected_job:
		return equipped_grade
	var g := top_grade(job)
	return g if g > 0 else 1

func owns_job(job: String) -> bool:
	return (owned_grades.get(job, []) as Array).size() > 0

## 다음 제작 가능 등급(보유 최고+1, 5 초과/미보유면 0)
func next_grade(job: String) -> int:
	var g := top_grade(job)
	if g <= 0 or g >= 5:
		return 0
	return g + 1

func craft_grade_cost(job: String) -> int:
	var ng := next_grade(job)
	return GRADE_COST[ng - 2] if ng >= 2 else 0

## 다음 등급 승급에 필요한 재료(없으면 {}) - 2등급만 정의, 3~5는 코인만.
func grade_mats(job: String) -> Dictionary:
	var ng := next_grade(job)
	return GRADE_CRAFT.get(job, {}).get(ng, {})

func can_craft_grade(job: String) -> bool:
	var ng := next_grade(job)
	if stage_major == 1 and (ng > 2 or (stage_minor <= GRADE_UNLOCK_STAGE and not cleared_stages.has(GRADE_UNLOCK_STAGE))):
		return false
	if ng < 2 or coins < craft_grade_cost(job):
		return false
	var mats := grade_mats(job)
	for mid in mats:
		if mat_count(mid) < int(mats[mid]):
			return false
	return true

## 합성 승급: 직전 등급 장비 + 재료 + 코인 → 다음 등급. 직전 등급은 소모(0/1개).
func craft_grade(job: String) -> bool:
	if not can_craft_grade(job):
		return false
	var ng := next_grade(job)
	coins -= craft_grade_cost(job)
	var mats := grade_mats(job)
	for mid in mats:
		materials[mid] = mat_count(mid) - int(mats[mid])
	_remove_grade(job, ng - 1)              # 직전 등급 소모
	_add_grade(job, ng)
	if job == selected_job and equipped_grade == ng - 1:
		equipped_grade = ng                 # 소모된 등급을 장착 중이었으면 새 등급 장착
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

## 보유 등급 세트에 등급 추가(중복 방지·정렬)
func _add_grade(job: String, g: int) -> void:
	var a: Array = owned_grades.get(job, [])
	if g >= 1 and not a.has(g):
		a.append(g)
		a.sort()
	owned_grades[job] = a

## 보유 등급 세트에서 등급 제거(합성 소모)
func _remove_grade(job: String, g: int) -> void:
	var a: Array = owned_grades.get(job, [])
	a.erase(g)
	owned_grades[job] = a

## [개발자] 직업+등급 즉시 장착(1~grade 전부 보유 처리)
func dev_set_job(job: String, grade: int) -> void:
	if not unlocked_jobs.has(job):
		unlocked_jobs.append(job)
	for g in range(1, grade + 1):
		_add_grade(job, g)
	selected_job = job
	equipped_grade = clampi(grade, 1, 5)

## --- 소모품 (상점 구매·보유, 시스템밸런스 §5.4) ---
## Bought inventory is shared by loadout slots and actual combat consumption.
## type: "food"(소모품 도감) / "toy"(장난감 도감) - 전투에선 동일 슬롯 일회용. 도감 분류용.
## Per battle: at most five of each type, shared even across duplicate slots.
const CONSUMABLE_UNLOCK_STAGES := {"mousetrap": 9}
const CONSUMABLES := {
	"bandage":     {"name": "낡은 붕대", "price": 40,  "type": "food", "desc": "체력 30 회복"},
	"milk":        {"name": "우유",      "price": 75,  "type": "food", "desc": "체력 70 회복"},
	"anchovy":     {"name": "말린 멸치", "price": 50,  "type": "food", "desc": "8초 공격 +50%"},
	"firecracker": {"name": "폭죽",      "price": 80,  "type": "toy",  "desc": "광역 60 데미지"},
	"bomb":        {"name": "폭탄",      "price": 150, "type": "toy",  "desc": "광역 120 데미지"},
	"pepper":      {"name": "후추통",    "price": 70,  "type": "toy",  "desc": "5초 광역 둔화(피해 없음)"},
	"mousetrap":   {"name": "쥐덫",      "price": 90,  "type": "toy",  "desc": "설치 - 밟은 적 3초 묶음"},
}
var inventory := {"bandage": 0, "milk": 0, "anchovy": 0, "firecracker": 0, "bomb": 0, "pepper": 0, "mousetrap": 0}
## 전투 준비 소모품 슬롯(종류만 저장, 양은 inventory 따라감) - 로드맵 4단계
var item_slots := ["", "", ""]

func consumable_price(id: String) -> int:
	return int(CONSUMABLES.get(id, {}).get("price", 0))

func can_buy_consumable(id: String) -> bool:
	var gate: int = CONSUMABLE_UNLOCK_STAGES.get(id,0)
	if gate > 0 and stage_minor <= gate and not cleared_stages.has(gate):
		return false
	return CONSUMABLES.has(id) and coins >= consumable_price(id)

func buy_consumable(id: String) -> bool:
	if not can_buy_consumable(id):
		return false
	coins -= consumable_price(id)
	inventory[id] = int(inventory.get(id, 0)) + 1
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

## --- 전리품 인벤토리 (드랍·매입·제작, 시스템밸런스 §5.2) ---
## sell=맥스 매입가(§5.2-C). 표시 순서대로 MAT_ORDER.
const MATERIALS := {
	# 부위/장비(침입자 드랍)
	"fur_gray":        {"name": "회색쥐 털",   "sell": 2},
	"fur_black":       {"name": "검은쥐 털",   "sell": 4},
	"wheel":           {"name": "롤러 바퀴",   "sell": 3},
	"sack":            {"name": "포대 조각",   "sell": 3},
	"bat_wing":        {"name": "박쥐 날개",   "sell": 3},
	"sparrow_feather": {"name": "참새 깃털",   "sell": 3},
	"honey_drop":      {"name": "벌꿀",        "sell": 4},
	"spider_silk":     {"name": "거미줄 실",   "sell": 3},
	# 연상 잡템(침입자 드랍 10%) - 매입가 출처: 기획_전리품보석도감.md §2 (플레이테스트 튜닝 대상)
	"cheese_crumb":    {"name": "치즈 부스러기", "sell": 1},
	"cheese":          {"name": "치즈 조각",   "sell": 4},
	"nail":            {"name": "녹슨 못",     "sell": 2},
	"button":          {"name": "단추",        "sell": 2},
	"thread_spool":    {"name": "실패",        "sell": 2},
	"safety_pin":      {"name": "옷핀",        "sell": 2},
	"cotton":          {"name": "솜뭉치",      "sell": 1},
	"bread":           {"name": "빵 조각",     "sell": 1},
	"honeycomb":       {"name": "벌집",        "sell": 4},
	# 보석 18종 사다리(등급별 독립 드랍 · §5.5) - 자갈~다이아
	"gem_gravel":      {"name": "얼룩 자갈",     "sell": 15},
	"gem_pebble":      {"name": "빛나는 조약돌", "sell": 30},
	"gem_shell":       {"name": "조개껍데기",   "sell": 55},
	"gem_marble":      {"name": "유리구슬",     "sell": 90},
	"gem_glass_bead":  {"name": "투명 구슬",    "sell": 140},
	"gem_agate":       {"name": "마노",        "sell": 220},
	"gem_quartz":      {"name": "수정 원석",    "sell": 340},
	"gem_amber":       {"name": "호박",        "sell": 520},
	"gem_amethyst":    {"name": "자수정",      "sell": 800},
	"gem_garnet":      {"name": "석류석",      "sell": 1250},
	"gem_rose":        {"name": "로즈쿼츠",     "sell": 1900},
	"gem_teal":        {"name": "청록석",      "sell": 2900},
	"gem_sapphire":    {"name": "사파이어",    "sell": 4400},
	"gem_emerald":     {"name": "에메랄드",     "sell": 6800},
	"gem_pearl":       {"name": "진주",        "sell": 10500},
	"gem_teardrop":    {"name": "눈물 수정",    "sell": 16000},
	"gem_ruby":        {"name": "루비",        "sell": 25000},
	"gem_diamond":     {"name": "다이아몬드",  "sell": 50000},
}

## 전리품·보석 도감 노출 설명(인벤토리/클리어 화면 탭 시 툴팁). 문구 출처=기획_전리품보석도감.md(노출 문구만, 〔내부용〕 제외).
## ★도감과 같은 커밋에서 함께 고친다(개발원칙 7). 두 줄 구성은 \n으로 보존.
const MAT_DESC := {
	"fur_gray":        "졸병 쥐들이 우르르 몰려오다 흘리고 간 까칠한 잿빛 털 뭉치.\n값은 헐하지만, 솜씨 좋은 손에 들어가면 제법 쓸모가 있다.",
	"fur_black":       "한 수 위 고참 쥐의 뻣뻣하고 윤기 도는 검은 털.\n회색 털보다 손맛이 좋아 값도 조금 더 쳐준다.",
	"wheel":           "롤러쥐의 스케이트에서 떨어져 나온 작은 쇠바퀴. 아직도 데구루루 잘 구른다.\n고물이라 헐값이지만, 굴러가는 데는 쓸모 있다.",
	"sack":            "투척쥐가 돌을 담아 끌고 다니던 거친 자루의 찢긴 조각.\n천이라 값은 헐하지만 질기다.",
	"bat_wing":        "처마 밑 훼방꾼이 떨군 얇고 가벼운 막 날개.\n가볍기만 하고 값은 영 안 나간다.",
	"sparrow_feather": "급강하하던 날쌘돌이가 남기고 간 보드라운 깃털 한 줌.\n헐값이지만 만지면 기분은 좋다.",
	"honey_drop":      "침입자 벌이 떨군 끈적하고 달콤한 황금빛 꿀 한 방울.\n달콤한 만큼 다른 잡템보단 조금 값이 나간다.",
	"spider_silk":     "매복꾼 거미가 뽑아내던 질기고 끈끈한 은빛 실.\n값은 별로라도 무언가 묶는 데는 으뜸이다.",
	"cheese_crumb":    "회색쥐가 노리던 치즈에서 떨어진 자잘한 부스러기. 고소한 냄새가 솔솔 난다.\n가장 흔하고 가장 헐하지만, 청소부에겐 요긴하다.",
	"cheese":          "검은쥐가 야무지게 챙겨가던 제법 큼직한 치즈 한 덩이.\n부스러기보다 값이 나간다.",
	"nail":            "롤러쥐 스케이트에 박혀 있던 구부정하고 녹슨 못 하나.\n고물이지만 악기를 손볼 땐 이만한 게 없다.",
	"button":          "어디선가 떨어져 나온 낡은 단추. 쥐도 거미도 어쩐 일인지 곧잘 물고 다닌다.",
	"thread_spool":    "투척쥐가 포대를 꿰매던 실이 칭칭 감긴 작은 나무 실패.",
	"safety_pin":      "검은 투척쥐가 자루를 여미는 데 쓰던, 작게 반짝이는 옷핀.",
	"cotton":          "박쥐 둥지에서 빠져나온 폭신폭신한 솜 한 덩이.\n가볍고 값도 가볍다.",
	"bread":           "참새가 물고 다니던, 딱딱하게 굳은 빵 한 조각.",
	"honeycomb":       "침입자 벌이 짓다 만 육각형 밀랍 벌집 조각. 달콤한 향이 배어 있다.\n잡템치곤 제법 값이 나간다.",
	"gem_gravel":      "길바닥에 흔히 굴러다니는 작은 돌멩이. 그래도 반들반들하다.\n헐값이지만, 누군가는 이런 사소한 것에도 살며시 마음을 열지 모른다.",
	"gem_pebble":      "물가에서 곱게 닳은 동글동글한 돌. 손에 쥐면 어쩐지 기분이 좋다.\n큰 값은 못 되지만, 작은 정성으로 건네기엔 나쁘지 않다.",
	"gem_shell":       "바닷바람 냄새가 밴 무지갯빛 조개껍데기.\n귀에 대면 파도 소리가 들린다나. 선물하면 살짝 웃어줄지도 모른다.",
	"gem_marble":      "햇빛에 비추면 알록달록 빛나는 작은 유리알.\n헐값은 겨우 면했다. 누군가의 주머니에 살짝 넣어주면 좋아할 것 같다.",
	"gem_glass_bead":  "티 없이 맑은 유리구슬. 들여다보면 세상이 거꾸로 담긴다.\n맑은 만큼 마음도 비쳐 보일까. 건네면 한참을 들여다볼 것 같다.",
	"gem_agate":       "은은한 줄무늬가 감도는 매끈한 돌. 제법 손맛이 난다.\n이쯤 되면 푼돈은 넘는다. 선물로 내밀어도 모양새가 산다.",
	"gem_quartz":      "거칠게 깎인 채로도 영롱하게 빛나는 수정 덩어리.\n값이 쏠쏠하다. 바치면 제법 기뻐할 만하다.",
	"gem_amber":       "오랜 세월 굳은 황금빛 송진. 안에 작은 벌레가 갇혀 있기도 하다.\n값도 쏠쏠하고, 선물하면 신기해하며 들여다볼 것이다.",
	"gem_amethyst":    "영롱한 보랏빛 결정. 가만히 들여다보면 마음이 차분해진다.\n제법 쏠쏠한 값이지만, 누군가에게 선물하면 마음을 얻을 수 있을 것 같다.",
	"gem_garnet":      "잘 익은 석류알처럼 붉게 타오르는 보석.\n팔면 쏠쏠하지만, 이 정도 귀한 걸 건네면 마음이 크게 흔들릴 것이다.",
	"gem_rose":        "은은한 분홍빛이 감도는 사랑스러운 수정.\n한밑천 잡을 값이지만, 이 빛깔이라면 파는 게 도리어 아깝다.",
	"gem_teal":        "맑은 하늘과 바다를 한데 섞은 듯한 청록빛 돌.\n한밑천이 되는 귀물. 이런 걸 건네면 두고두고 기억될 것이다.",
	"gem_sapphire":    "깊은 밤하늘을 그대로 담은 듯한 새파란 보석.\n큰돈이 되지만, 이런 걸 선뜻 내미는 마음은 돈으로 살 수 없다.",
	"gem_emerald":     "싱그러운 초록빛이 깊고 영롱하게 빛나는 보석.\n한밑천을 훌쩍 넘는 값. 바치면 눈이 휘둥그레질 것이다.",
	"gem_pearl":       "은은한 빛을 머금은 둥근 진주. 흠 하나 없이 곱다.\n귀물 중의 귀물. 이런 걸 받고 마음이 안 흔들릴 이가 있을까.",
	"gem_teardrop":    "한 방울 눈물이 그대로 굳은 듯, 맑고도 애틋하게 빛나는 수정.\n값을 매기기 아까운 귀물. 건네는 순간 진심이 그대로 전해질 것이다.",
	"gem_ruby":        "타오르는 불꽃을 가둔 듯 새빨간 보석. 보기만 해도 가슴이 뛴다.\n이쯤 되면 보물. 평생 단 한 번의 선물로 삼아도 모자라지 않는다.",
	"gem_diamond":     "세상 무엇보다 단단하고 눈부신 결정. 전설 속에서나 보던 보물.\n팔면 한 재산이지만, 이걸 누군가에게 바친다면 그건 곧 마음 전부를 건네는 일이다.",
}

const MAT_ORDER := ["fur_gray", "fur_black", "wheel", "sack", "bat_wing", "sparrow_feather", "honey_drop", "spider_silk", "cheese_crumb", "cheese", "nail", "button", "thread_spool", "safety_pin", "cotton", "bread", "honeycomb", "gem_gravel", "gem_pebble", "gem_shell", "gem_marble", "gem_glass_bead", "gem_agate", "gem_quartz", "gem_amber", "gem_amethyst", "gem_garnet", "gem_rose", "gem_teal", "gem_sapphire", "gem_emerald", "gem_pearl", "gem_teardrop", "gem_ruby", "gem_diamond"]
## 보석 사다리 순서(자갈→다이아) - 펄 헌납·도감 등에서 사용
const GEM_ORDER := ["gem_gravel", "gem_pebble", "gem_shell", "gem_marble", "gem_glass_bead", "gem_agate", "gem_quartz", "gem_amber", "gem_amethyst", "gem_garnet", "gem_rose", "gem_teal", "gem_sapphire", "gem_emerald", "gem_pearl", "gem_teardrop", "gem_ruby", "gem_diamond"]
var materials := {}   # id -> 보유 수 (lazy: 없으면 0)
var run_loot := {}    # 이번 전투에서 얻은 전리품(클리어 화면 표시용, 세이브 안 함)
var run_coins: int = 0   # 이번 전투에서 번 코인(처치+첫클리어 보너스, 클리어 화면 표시용)

## 전투 시작 시 호출 - 이번 판 전리품 집계 리셋 + 곳간 축복 동전 배율 + 축복 1회 소비
## (player._ready가 game._ready보다 먼저 실행되어 발톱·배는 이미 적용된 뒤 여기서 소비됨)
func start_battle_loot() -> void:
	run_loot = {}
	run_coins = 0
	run_coin_mult = (1.0 + blessing_pct("coin")) if selected_blessing == "coin" else 1.0
	selected_blessing = ""   # 축복은 1회용 - 매 출격마다 펄에게 다시 받아야 함(§5.5)

## 코인 획득(보유 + 이번 판 집계 동시). 처치 코인·첫클리어 보너스가 호출.
func add_coins(n: int) -> void:
	coins += n
	run_coins += n

func add_material(id: String, n: int = 1) -> void:
	materials[id] = int(materials.get(id, 0)) + n
	run_loot[id] = int(run_loot.get(id, 0)) + n   # 이번 판 집계

## 클리어 화면용 - 이번 판 전리품 요약 문자열("회색쥐 털 ×4, 보석 ×1") / 없으면 ""
func run_loot_summary() -> String:
	var parts: Array = []
	for id in MAT_ORDER:
		var n: int = int(run_loot.get(id, 0))
		if n > 0:
			parts.append("%s ×%d" % [String(MATERIALS[id]["name"]), n])
	return ", ".join(parts)

func mat_count(id: String) -> int:
	return int(materials.get(id, 0))

func sell_material(id: String, n: int = 1) -> int:
	## n개 판매 → 얻은 코인 반환(보유보다 많으면 보유만큼). n<0 = 전량.
	if not MATERIALS.has(id):
		return 0
	var have := mat_count(id)
	if n < 0:
		n = have
	n = clampi(n, 0, have)
	if n <= 0:
		return 0
	var gain := n * int(MATERIALS[id]["sell"])
	materials[id] = have - n
	coins += gain
	if mode != "dev" and AUTOSAVE:
		save_game()
	return gain

## --- 직업 제작 (상점, 시스템밸런스 §5.2-B) ---
## 메이드 = 회색쥐 털×12 + 포대 조각×2 + 치즈 부스러기×4 + 코인500
## 음악가 = 회색쥐 털×12 + 롤러 바퀴×2 + 녹슨 못×1 + 코인500
const CRAFT_RECIPES := {
	"maid": {"name": "메이드", "coin": 500, "mats": {"fur_gray": 12, "sack": 2, "cheese_crumb": 4}},
	"jazz": {"name": "음악가", "coin": 500, "mats": {"fur_gray": 12, "wheel": 2, "nail": 1}},
}

## 1등급(이름없는) 제작 가능? - 레시피 있고, 아직 1등급 미보유, 상점에 노출(해금)됐고, 자원 충분.
##  (unlocked_jobs = "상점 제작 노출" / owns_job = "이미 1등급 보유" - 새 모델: 둘은 별개)
func can_craft_job(job: String) -> bool:
	if not CRAFT_RECIPES.has(job) or owns_job(job) or not is_job_unlocked(job):
		return false
	var r: Dictionary = CRAFT_RECIPES[job]
	if coins < int(r["coin"]):
		return false
	for mid in r["mats"]:
		if mat_count(mid) < int(r["mats"][mid]):
			return false
	return true

func craft_job(job: String) -> bool:
	if not can_craft_job(job):
		return false
	var r: Dictionary = CRAFT_RECIPES[job]
	coins -= int(r["coin"])
	for mid in r["mats"]:
		materials[mid] = mat_count(mid) - int(r["mats"][mid])
	if not unlocked_jobs.has(job):
		unlocked_jobs.append(job)
	_add_grade(job, 1)   # 1등급(이름없는) 장비를 보유로 추가
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

## --- 스킬 시스템 (로드맵 5단계, 시스템밸런스 §4.2·§2.4·§2.2) ---
## order: 1번째(1-9,250) / 2번째(1-15,500) / 3번째(1-17,1000). 1막 슬롯은 2칸.
## scaled: 데미지·수치가 Lv 배율(§2.2)을 받는지. cd: 쿨타임(초). base: Lv1 수치값.
## kind: 전투 발동 종류(combat). dur/pct 등은 Lv 불변(§규칙C).
const SKILL_UNLOCK_STAGES := [9,15,17]
const SKILLS := {
	# 보안관: 제어 / 생존 / 광역딜
	"warn_shot": {"job": "sheriff", "name": "경고 사격", "order": 1, "cd": 10.0, "price": 250,  "scaled": false, "kind": "stagger", "dur": 2.5, "desc": "다가오는 침입자 2~3초 멈칫 + 살짝 밀기"},
	"shield":    {"job": "sheriff", "name": "방패 자세", "order": 2, "cd": 18.0, "price": 500,  "scaled": false, "kind": "guard",   "dur": 4.0, "pct": 0.40, "desc": "4초 받는 피해 40%↓"},
	"support":   {"job": "sheriff", "name": "지원 요청", "order": 3, "cd": 35.0, "price": 1000, "scaled": true,  "kind": "barrage", "base": 60.0, "delay": 1.0, "desc": "1초 후 화면 전체 60×Lv"},
	# 메이드: 넉백딜 / 바닥제어 / 원거리광역
	"sweep":     {"job": "maid", "name": "대청소", "order": 1, "cd": 12.0, "price": 250,  "scaled": true,  "kind": "knockback", "base": 30.0, "desc": "전방 강제 넉백 + 30×Lv"},
	"wax":       {"job": "maid", "name": "왁스칠", "order": 2, "cd": 16.0, "price": 500,  "scaled": false, "kind": "slowfield", "dur": 4.0, "pct": 0.60, "width": 500.0, "desc": "4초 바닥 장판, 밟은 지상 적 이속 60%↓"},
	"plates":    {"job": "maid", "name": "접시 폭풍", "order": 3, "cd": 30.0, "price": 1000, "scaled": true,  "kind": "platestorm", "base": 25.0, "shots": 5, "spread": 60.0, "desc": "전방 접시 5개, 각 25×Lv"},
	# 음악가: 광역딜 / 스턴 / 자가버프
	"discord":   {"job": "jazz", "name": "불협화음", "order": 1, "cd": 10.0, "price": 250,  "scaled": true,  "kind": "aoe_slow", "base": 35.0, "slow_dur": 1.5, "desc": "전방 35×Lv + 1.5초 둔화"},
	"lullaby":   {"job": "jazz", "name": "자장가", "order": 2, "cd": 20.0, "price": 500,  "scaled": false, "kind": "stun", "dur": 2.0, "desc": "범위 2초 스턴"},
	"encore":    {"job": "jazz", "name": "앵콜", "order": 3, "cd": 30.0, "price": 1000, "scaled": false, "kind": "selfbuff", "dur": 6.0, "aspd": 0.40, "mspd": 0.20, "desc": "6초 공속+40%·이속+20%"},
}
var owned_skills: Array = []                                  # 보유 스킬 id
var equipped_skills := {"sheriff": [], "maid": [], "jazz": []}  # job -> 장착 슬롯 배열

## 현재 직업×Lv 활성 슬롯 수(§2.2): 맨몸 0 / Lv1·2 2 / Lv3·4 3 / Lv5 4
func skill_slots(job: String = "") -> int:
	var j := job if job != "" else selected_job
	if j == "base":
		return 0
	var g := equipped_grade if j == selected_job else top_grade(j)
	if g >= 5:
		return 4
	if g >= 3:
		return 3
	return 2

func owns_skill(id: String) -> bool:
	return owned_skills.has(id)

## 보유 직업, 미보유 스킬, 만남 스테이지 통과, 코인 충분.
func can_buy_skill(id: String) -> bool:
	if not SKILLS.has(id) or owns_skill(id):
		return false
	var s: Dictionary = SKILLS[id]
	if not owns_job(s["job"]):
		return false
	var unlock_stage: int = SKILL_UNLOCK_STAGES[int(s["order"]) - 1]
	if stage_minor <= unlock_stage and not cleared_stages.has(unlock_stage):
		return false
	return coins >= int(s["price"])

func buy_skill(id: String) -> bool:
	if not can_buy_skill(id):
		return false
	coins -= int(SKILLS[id]["price"])
	owned_skills.append(id)
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

## 직업의 보유 스킬 id 목록
func owned_for(job: String) -> Array:
	var out: Array = []
	for id in owned_skills:
		if SKILLS.has(id) and SKILLS[id]["job"] == job:
			out.append(id)
	return out

## 직업의 장착 스킬(활성 슬롯 수로 자른 것)
func equipped_for(job: String) -> Array:
	var arr: Array = equipped_skills.get(job, [])
	var n := skill_slots(job)
	return arr.slice(0, n) if arr.size() > n else arr

func is_equipped(job: String, id: String) -> bool:
	return equipped_for(job).has(id)

func equip_skill(job: String, id: String) -> bool:
	if not owns_skill(id) or SKILLS.get(id, {}).get("job", "") != job:
		return false
	var arr: Array = equipped_skills.get(job, [])
	if arr.has(id):
		return true
	if arr.size() >= skill_slots(job):
		return false
	arr.append(id)
	equipped_skills[job] = arr
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

func unequip_skill(job: String, id: String) -> bool:
	var arr: Array = equipped_skills.get(job, [])
	arr.erase(id)
	equipped_skills[job] = arr
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

## 스킬 수치(데미지/회복 등) - scaled면 §2.2 Lv 배율 곱함
func skill_value(id: String) -> float:
	var s: Dictionary = SKILLS.get(id, {})
	var v := float(s.get("base", 0.0))
	if bool(s.get("scaled", false)):
		v *= level_mult()   # 장착 등급 배율(전투 중 = 장착 직업의 스킬)
	return v

## --- 동료(호루라기) 시스템 (로드맵 6단계, 시스템밸런스 §5.5-B) ---
## 만남(meet 스테이지·무료 이벤트) 후 호루라기를 맥스에서 구매. 슬롯 1개 → 매 판 택1, 전투 중 호출.
## kind: 전투 발동 종류. meet: 만남 스테이지(1-13/1-16).
const COMPANIONS := {
	"dove":      {"name": "비둘기", "price": 300, "cd": 22.0, "meet": 13, "kind": "dove_bomb",  "dmg": 10.0, "slow_dur": 3.0, "slow_pct": 0.40, "desc": "전방 광역 똥 폭격 - 3초 둔화 40%↓ + 딜"},
	"chihuahua": {"name": "치와와", "price": 500, "cd": 30.0, "meet": 16, "kind": "dog_charge", "dmg": 5.0,  "desc": "좌→우로 달리며 지상 침입자 전부 밀어냄"},
}
const COMPANION_ORDER := ["dove", "chihuahua"]
var owned_companions: Array = []      # 보유(호루라기 구매) 동료 id
var equipped_companion: String = ""   # 장착(매 판 택1) 동료 id

func owns_companion(id: String) -> bool:
	return owned_companions.has(id)

## 1막 구매 가능: 미보유 + 코인 충분 (기획상 meet 이벤트 후지만, 상점이 테스트 상시노출이라 코인만 게이팅)
func can_buy_companion(id: String) -> bool:
	if not COMPANIONS.has(id) or owns_companion(id):
		return false
	if stage_minor <= int(COMPANIONS[id]["meet"]) and not cleared_stages.has(int(COMPANIONS[id]["meet"])):
		return false
	return coins >= int(COMPANIONS[id]["price"])

func buy_companion(id: String) -> bool:
	if not can_buy_companion(id):
		return false
	coins -= int(COMPANIONS[id]["price"])
	owned_companions.append(id)
	if equipped_companion == "":
		equipped_companion = id   # 첫 동료는 자동 장착
	if mode != "dev" and AUTOSAVE:
		save_game()
	return true

func equip_companion(id: String) -> void:
	if id == "" or owns_companion(id):
		equipped_companion = id   # ""(해제) 또는 보유 동료
		if mode != "dev" and AUTOSAVE:
			save_game()

## [개발자용] 동료 둘 다 지급 + 첫 동료 장착 (동료 테스트)
func dev_grant_companions() -> void:
	owned_companions = ["dove", "chihuahua"]
	equipped_companion = "dove"

## --- 펄: 출격 축복 + 호감도(보석 헌납) (로드맵 6단계, 시스템밸런스 §5.5) ---
## 1-5 해금. 출격 전 축복 1개 택1(매 판). 보석 헌납 → 호감도 누적 → 레벨↑ → 축복 강화.
const BLESSINGS := {
	"claw":  {"name": "맹수의 발톱", "kind": "atk",  "desc": "이번 판 공격력 +"},
	"belly": {"name": "튼튼한 배",   "kind": "hp",   "desc": "이번 판 체력 +"},
	"coin":  {"name": "부자집 곳간", "kind": "coin", "desc": "이번 판 동전 획득 +"},
}
const BLESSING_ORDER := ["claw", "belly", "coin"]
const GEM_FAVOR := {"gem_gravel": 1, "gem_pebble": 1, "gem_shell": 2, "gem_marble": 2, "gem_glass_bead": 3, "gem_agate": 4, "gem_quartz": 6, "gem_amber": 8, "gem_amethyst": 12, "gem_garnet": 17, "gem_rose": 24, "gem_teal": 33, "gem_sapphire": 45, "gem_emerald": 62, "gem_pearl": 85, "gem_teardrop": 115, "gem_ruby": 155, "gem_diamond": 200}
const FAVOR_THRESHOLDS := [40, 120, 320, 800]   # Lv2/Lv3/Lv4/Lv5 누적 호감도(가속 곡선, 2026-06-04 재계산). Lv3=1막 현실 천장 / Lv4·5=2막+
var pearl_favor: int = 0          # 누적 호감도
var selected_blessing: String = ""   # 이번 판 축복("claw"/"belly"/"coin"/"")
var run_coin_mult: float = 1.0    # 이번 판 동전 배율(곳간 축복)

func pearl_unlocked() -> bool:
	return stage_minor >= 6 or cleared_stages.has(5)   # 1-5 클리어 후

func pearl_level() -> int:
	var lv := 1
	for t in FAVOR_THRESHOLDS:
		if pearl_favor >= int(t):
			lv += 1
	return lv

func favor_to_next() -> int:
	var lv := pearl_level()
	if lv > FAVOR_THRESHOLDS.size():
		return 0   # Lv5 만렙
	return int(FAVOR_THRESHOLDS[lv - 1]) - pearl_favor

## 축복 효과 %: 공격/체력 = 15%~30% / 동전 = 25%~50% (호감도 Lv1~5 강화, §5.5)
func blessing_pct(kind: String) -> float:
	var lv := pearl_level()
	if kind == "coin":
		return 0.25 + float(lv - 1) * 0.0625
	return 0.15 + float(lv - 1) * 0.0375

func set_blessing(id: String) -> void:
	selected_blessing = id if BLESSINGS.has(id) else ""
	if mode != "dev" and AUTOSAVE:
		save_game()

## 보석 헌납 → 호감도. 헌납한 favor 반환(0=실패)
func donate_gem(id: String) -> int:
	if not GEM_FAVOR.has(id) or mat_count(id) <= 0:
		return 0
	materials[id] = mat_count(id) - 1
	var g := int(GEM_FAVOR[id])
	pearl_favor += g
	if mode != "dev" and AUTOSAVE:
		save_game()
	return g

## 선택 직업: "base"(맨몸) / "sheriff"(보안관) / "maid"(메이드) / "jazz"(음악가)
var selected_job: String = "base"

## --- 스테이지 진행 ---
var stage_major: int = 1
var stage_minor: int = 1

## 해금된 직업(플레이어 모드). 항상 맨몸 포함. 해금 타임라인(§6-A):
##   1-3 클리어(→1-4) = 보안관 / 1-7 클리어(→1-8) = 메이드·음악가.
##   (본 게임에선 1-7 상점 구매지만 상점 전이라 클리어로 해금 - 상점 붙으면 구매로 교체.)
## 개발자 모드는 이 값과 무관(개발자 메뉴에서 4종 자유 선택).
var unlocked_jobs: Array = ["base"]

## 첫 클리어한 스테이지(파밍 재클리어 시 보너스 중복 방지)
var cleared_stages: Array = []


func is_job_unlocked(job: String) -> bool:
	return unlocked_jobs.has(job)


## 첫 클리어 코인 = 별 차등(§5.7). base에 별 배수를 곱함. 계수는 상수(추후 튜닝).
const FIRST_CLEAR_STAR2_MULT := 1.5   # ★2 = round(base × 1.5)
const FIRST_CLEAR_STAR3_MULT := 2.0   # ★3 = base × 2

## 스테이지 클리어 보상 - 첫 클리어면 보너스 코인 지급(파밍은 0). 지급액 반환(연출용).
##   base = 20 + 5×스테이지번호 (§5.1) + 보스 보너스(1-10 +100 / 1-20 +200)
##   별 차등: ★1=base / ★2=round(base×1.5) / ★3=base×2 (첫 클리어 시점 별로 1회 고정).
func award_stage_clear(stars: int = 1) -> int:
	if cleared_stages.has(stage_minor):
		return 0
	cleared_stages.append(stage_minor)
	if UNLOCK_STAGES.has(stage_minor) and not unlock_seen.has(stage_minor):
		unlock_pending = stage_minor
	if stage_minor == 9:
		inventory["mousetrap"] = int(inventory.get("mousetrap",0)) + 1
	var base := 20 + 5 * stage_minor
	if stage_minor == 10:
		base += 100
	elif stage_minor == 20:
		base += 200
	var mult := 1.0
	if stars >= 3:
		mult = FIRST_CLEAR_STAR3_MULT
	elif stars == 2:
		mult = FIRST_CLEAR_STAR2_MULT
	var bonus := int(round(base * mult))
	add_coins(bonus)   # 보유 + 이번 판 집계
	return bonus


# -- ★ 스테이지 별점 시스템 (시스템밸런스 §5.7) ------------------------------
#   클리어 "전투 실시간" 기준 ★1~3. 별=추가 당근일 뿐 진행 게이팅 금지(BM 원칙).
#   계수는 상수(추후 난이도별 튜닝 가능). 시작값 - 플레이테스트 튜닝 대상.
const STAR_PER_WAVE_T2 := 30.0   # 일반: ★2 기준 = 웨이브수 × 30s
const STAR_PER_WAVE_T3 := 20.0   # 일반: ★3 기준 = 웨이브수 × 20s
const STAR_BOSS_T2 := 180.0      # 보스(1-10/1-20): ★2 = 180s
const STAR_BOSS_T3 := 120.0      # 보스: ★3 = 120s
const BOSS_STAGES := [10, 20]
const STAR2_GEMS := ["gem_gravel", "gem_pebble", "gem_shell"]                 # ★2 첫클리어 = 하급 보석 랜덤(사다리 #1~3)
const STAR3_GEMS := ["gem_marble", "gem_glass_bead", "gem_agate", "gem_quartz"] # ★3 = 중급 보석 랜덤(#4~7)
## 구간 올스타(전부 ★3) 컬렉션 보상 - 각 1회
const ALLSTAR_SEGMENTS := [
	{"id": "act1_1_10",  "from": 1,  "to": 10, "gem": "gem_amethyst"},   # 자수정
	{"id": "act1_11_20", "from": 11, "to": 20, "gem": "gem_rose"},        # 로즈쿼츠
	{"id": "act1_full",  "from": 1,  "to": 20, "gem": "gem_sapphire"},    # 사파이어
]

func _stage_wave_count(stage: int) -> int:
	if Enemies.STAGE_WAVES.has(stage):
		return (Enemies.STAGE_WAVES[stage] as Array).size()
	return 2

func star_time_t3(stage: int) -> float:
	return STAR_BOSS_T3 if stage in BOSS_STAGES else _stage_wave_count(stage) * STAR_PER_WAVE_T3
func star_time_t2(stage: int) -> float:
	return STAR_BOSS_T2 if stage in BOSS_STAGES else _stage_wave_count(stage) * STAR_PER_WAVE_T2

## 클리어 시간(초) → ★1~3 (클리어만 하면 무조건 ★1).
func rate_stars(stage: int, clear_time: float) -> int:
	if clear_time <= star_time_t3(stage):
		return 3
	if clear_time <= star_time_t2(stage):
		return 2
	return 1

func _star_key(stage: int) -> String:
	return "%d-%d" % [stage_major, stage]

func best_star(stage: int) -> int:
	return int(stage_stars.get(_star_key(stage), 0))

## 별 최고기록 갱신(max). 갱신된 best 반환.
func record_star(stage: int, stars: int) -> int:
	var k := _star_key(stage)
	var b := maxi(int(stage_stars.get(k, 0)), stars)
	stage_stars[k] = b
	return b

## 첫 클리어 별 차등 보석 id(★1=없음). 첫 클리어 1회만 호출(중복 지급 금지는 호출측 책임).
func first_clear_star_gem(stars: int) -> String:
	if stars >= 3:
		return STAR3_GEMS[randi() % STAR3_GEMS.size()]
	if stars == 2:
		return STAR2_GEMS[randi() % STAR2_GEMS.size()]
	return ""

## 구간 정의 조회(id로). 없으면 {}.
func allstar_segment(seg_id: String) -> Dictionary:
	for seg in ALLSTAR_SEGMENTS:
		if String(seg["id"]) == seg_id:
			return seg
	return {}

## 구간 진행도 Vector2i(★3 스테이지 수, 구간 스테이지 총수). 스테이지 맵 띠 표시용.
func allstar_segment_progress(seg_id: String) -> Vector2i:
	var seg := allstar_segment(seg_id)
	if seg.is_empty():
		return Vector2i.ZERO
	var done := 0
	for s in range(int(seg["from"]), int(seg["to"]) + 1):
		if best_star(s) >= 3:
			done += 1
	return Vector2i(done, int(seg["to"]) - int(seg["from"]) + 1)

## 구간 올스타 보상 수령 가능? (구간 전부 best★3 & 아직 미수령)
func can_claim_allstar(seg_id: String) -> bool:
	if allstar_claimed.has(seg_id):
		return false
	var p := allstar_segment_progress(seg_id)
	return p.y > 0 and p.x >= p.y

## [받기] 수령 - 보석 1개 지급 + allstar_claimed 기록(중복 방지). 지급한 보석 id 반환(실패 시 "").
##   ※ 별점 로직(클리어)은 자동 지급하지 않음 - 수령은 오직 스테이지 맵 [받기]로(수동).
func claim_allstar(seg_id: String) -> String:
	if not can_claim_allstar(seg_id):
		return ""
	var seg := allstar_segment(seg_id)
	var gem := String(seg["gem"])
	allstar_claimed.append(seg_id)
	add_material(gem)
	if mode != "dev" and AUTOSAVE:
		save_game()
	return gem

## 1막 별 진행도(획득 별 합, 최대 60 = 20스테이지×3).
func allstar_progress() -> Vector2i:
	var earned := 0
	for s in range(1, 21):
		earned += best_star(s)
	return Vector2i(earned, 60)


## 클리어 이벤트 텍스트(로드맵 2-B) - 해당 스테이지 클리어 시 띄울 해금 이벤트. 없으면 "".
## Full stories and next-action cards live in unlock_content.gd / event.gd.
## 해금 이벤트 씬으로 넘길 때, 방금 깬 스테이지 번호(이벤트 씬이 읽고 0으로 리셋). 세이브 안 함(전환용)
var pending_event_stage: int = 0
const UNLOCK_STAGES := [3,5,7,9,10,13,15,16,17,19,20]
var unlock_pending := 0
var unlock_seen: Array = []
# Ephemeral destination, never a save-file requirement.
var shop_focus := "suggest"
func pending_unlock_stage() -> int:
	return unlock_pending if UNLOCK_STAGES.has(unlock_pending) and not unlock_seen.has(unlock_pending) else 0
func finish_unlock(stage: int) -> void:
	if UNLOCK_STAGES.has(stage) and not unlock_seen.has(stage):
		unlock_seen.append(stage)
	if unlock_pending == stage:
		unlock_pending = 0
	if stage == 20:
		act1_ending_seen = true
	# Caller persists story completion and stage advancement together.


func clear_event_for(stage: int) -> String:
	if not UNLOCK_STAGES.has(stage):
		return ""
	var info: Dictionary = preload("res://scripts/unlock_content.gd").offer(stage)
	return "%s\n%s" % [info.title,info.body]


## [개발자용] 현재 선택 직업의 스킬을 전부 지급 + 슬롯만큼 장착 (스킬 테스트)
func dev_grant_skills() -> void:
	var job := selected_job
	if job == "base":
		job = "sheriff"
		selected_job = "sheriff"
		if not unlocked_jobs.has("sheriff"):
			unlocked_jobs.append("sheriff")
	_add_grade(job, maxi(1, equipped_grade if job == selected_job else top_grade(job)))
	equipped_skills[job] = []
	for sid in SKILLS:
		if SKILLS[sid]["job"] == job:
			if not owned_skills.has(sid):
				owned_skills.append(sid)
			if equipped_skills[job].size() < skill_slots(job):
				equipped_skills[job].append(sid)


## 도달한(현재) 스테이지 기준으로 해금 직업 보강 - idempotent(세이브 로드 후에도 안전)
func _check_stage_unlocks() -> void:
	if stage_minor >= 4 or cleared_stages.has(3):                          # 1-3 클리어 → 보안관 "지급"(1등급 보유)
		if not unlocked_jobs.has("sheriff"):
			unlocked_jobs.append("sheriff")
		if not owns_job("sheriff"):
			_add_grade("sheriff", 1)
	if stage_minor >= 8 or cleared_stages.has(7):                          # 1-7 클리어 → 메이드·음악가
		if not unlocked_jobs.has("maid"):
			unlocked_jobs.append("maid")
		if not unlocked_jobs.has("jazz"):
			unlocked_jobs.append("jazz")


## "1-1" 같은 표시용 문자열
func stage_label() -> String:
	return "%d-%d" % [stage_major, stage_minor]


## 다음 스테이지로(클리어 시) - 도달 스테이지에 맞춰 직업 해금
func act1_complete() -> bool:
	return cleared_stages.has(20)


func advance_stage() -> void:
	stage_minor = mini(stage_minor + 1, 20)
	_check_stage_unlocks()


# -- 스테이지 맵 [재도전] 파밍 -----------------------------------------------
## 진행 프론티어(가장 멀리 도달한 스테이지 = 최고 클리어+1, 1~20). 파밍 복귀 시 여기로 되돌림.
func frontier_stage() -> int:
	var top := 0
	for s in cleared_stages:
		top = maxi(top, int(s))
	return clampi(top + 1, 1, 20)

## 맵에서 특정 스테이지 파밍 시작 - 진행 포인터를 덮지 않도록 replaying 플래그로 격리.
func begin_replay(n: int) -> void:
	replaying = true
	stage_minor = clampi(n, 1, 20)

## 파밍 종료 - 진행 포인터를 프론티어로 복원(맵 진입 전 위치로).
func finish_replay() -> void:
	replaying = false
	stage_minor = frontier_stage()


## 처음부터(필요 시) - 1-1, 맨몸만
## 세이브 파일 존재 여부(시작화면 [이어하기]/[처음부터] 분기용)
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

## 새 게임 - 진행·별점·올스타 전부 초기화하고 세이브 덮어쓰기. (설정·프롤로그본여부는 유지)
func new_game() -> void:
	reset_progress()
	stage_stars = {}
	allstar_claimed = []
	coachmark_seen = []
	if AUTOSAVE:
		save_game()

func reset_progress() -> void:
	unlock_pending = 0
	unlock_seen = []
	pending_event_stage = 0
	shop_focus = "suggest"
	act1_ending_seen = false
	story_rewards_claimed = []
	stage_stars = {}
	allstar_claimed = []
	coachmark_seen = []
	stage_major = 1
	stage_minor = 1
	replaying = false
	mode = "player"
	difficulty = 1.0
	cheats = {"godmode": false, "enemy_oneshot": false, "enemy_count_mult": 1.0}
	unlocked_jobs = ["base"]
	cleared_stages = []
	selected_job = "base"
	equipped_grade = 1
	owned_grades = {"base": [1]}
	coins = 0
	inventory = {"bandage": 0, "milk": 0, "anchovy": 0, "firecracker": 0, "bomb": 0, "pepper": 0, "mousetrap": 0}
	materials = {}
	item_slots = ["", "", ""]
	owned_skills = []
	equipped_skills = {"sheriff": [], "maid": [], "jazz": []}
	owned_companions = []
	equipped_companion = ""
	pearl_favor = 0
	selected_blessing = ""
	run_coin_mult = 1.0

## 직업별 기본 스탯 + 크리티컬
##  hp=체력 / ranged=원거리 / near=근거리 / atk_spd=공격속도 / move=이동배율
##  crit=크리율 / crit_type=크리효과(strike 강타·knockback 강넉백·stun 스턴) / crit_mult=강타 배수
##  rmode=원거리 발사방식(straight 일자 / lob 포물선던지기)
##  rlimit=일자 사거리(화면폭 대비 비율, 0=끝까지) / misfire=불발 확률(보안관)
##  rshape=투사체 모양(dot 흰원 / stone 회색돌 / plate 접시 / note 음표)
##  rdelay=공격 시작 후 실제 발사까지 딜레이(초) - 모션 타이밍 맞춤
const JOB_STATS := {
	"base":    {"hp": 80.0,  "ranged": 6.0,  "near": 8.0,  "atk_spd": 0.9, "move": 1.0,  "crit": 0.05, "crit_type": "strike",    "crit_mult": 1.5, "rmode": "lob",      "rlimit": 0.0, "misfire": 0.0,  "rshape": "stone", "rdelay": 0.2, "melee_targets": 2},
	"sheriff": {"hp": 140.0, "ranged": 13.0, "near": 11.0, "atk_spd": 0.8, "move": 1.0,  "crit": 0.15, "crit_type": "strike",    "crit_mult": 2.0, "rmode": "straight", "rlimit": 0.0, "misfire": 0.12, "rshape": "dot",   "rdelay": 0.12, "melee_targets": 2},
	"maid":    {"hp": 110.0, "ranged": 5.0,  "near": 18.0, "atk_spd": 1.0, "move": 1.25, "crit": 0.15, "crit_type": "knockback", "crit_mult": 1.0, "rmode": "lob",      "rlimit": 0.0, "misfire": 0.0,  "rshape": "plate", "rdelay": 0.2, "melee_targets": 3},
	"jazz":    {"hp": 90.0,  "ranged": 16.0, "near": 4.0,  "atk_spd": 0.9, "move": 0.9,  "crit": 0.12, "crit_type": "stun",      "crit_mult": 1.0, "rmode": "straight", "rlimit": 0.72, "misfire": 0.0,  "rshape": "note",  "rdelay": 0.0, "melee_targets": 2},
}


# ============================================================
#  직업 명칭 & 등급 표기 시스템
#   · 직업명 = 직업 + Lv 조합으로 결정(직업마다 Lv별 호칭 다름)
#   · 등급 라벨 = Lv만으로 결정(전 직업 공통), 색은 Lv별
#   · 맨몸(길냥이)은 Lv/등급 없음 - 직업명만
# ============================================================

## 직업별 Lv1~5 호칭. 맨몸은 단일("길냥이").
const JOB_TITLES := {
	"base":    ["길냥이"],
	"sheriff": ["견습 보안관", "부보안관", "보안관", "주 보안관", "보안관장"],
	"maid":    ["견습 메이드", "초급 메이드", "중급 메이드", "고급 메이드", "시녀장"],
	"jazz":    ["거리 악사", "연주자", "악장", "명연주자", "마에스트로"],
}

## 등급 라벨(Lv1~5 공통)
const RANK_LABELS := ["이름 없는 등급", "떠오르는 등급", "소문난 등급", "이름난 등급", "전설의 등급"]

## 등급 라벨 색(Lv1 회색 → Lv5 금색). 나중에 조정 가능하게 변수.
var rank_colors := [
	Color(0.45, 0.45, 0.45),  # Lv1 회색
	Color(0.16, 0.50, 0.85),  # Lv2 하늘
	Color(0.18, 0.60, 0.32),  # Lv3 초록
	Color(0.50, 0.30, 0.85),  # Lv4 보라
	Color(0.90, 0.55, 0.00),  # Lv5 금색
]

## ★보유 등급 세트 (직업 → 보유한 등급 Array, 정렬). 각 (직업×등급) = 별개 장비.
##   맨몸은 항상 [1](등급 개념 없음). 제작/해금/dev로 추가됨.
var owned_grades: Dictionary = {"base": [1]}
## 현재 장착된 직업의 등급(전투 배율·슬롯·표기에 쓰임). selected_job과 짝.
var equipped_grade: int = 1


## 맨몸은 등급 라벨이 없다
func has_rank(job: String) -> bool:
	return job != "base"


## 직업+등급 호칭 (예: 견습 보안관). grade 생략 시 표시용 등급 자동.
func job_title(job: String, grade: int = 0) -> String:
	var names: Array = JOB_TITLES.get(job, ["?"])
	var g := grade if grade > 0 else display_grade(job)
	return names[clampi(g - 1, 0, names.size() - 1)]


## 등급 라벨 텍스트 (맨몸은 "")
func rank_label(grade: int = 0, job: String = "") -> String:
	if job == "base":
		return ""
	var g := grade if grade > 0 else display_grade(job if job != "" else selected_job)
	return RANK_LABELS[clampi(g - 1, 0, RANK_LABELS.size() - 1)]


## 등급 라벨 색
func rank_color(grade: int = 0, job: String = "") -> Color:
	var g := grade if grade > 0 else display_grade(job if job != "" else selected_job)
	return rank_colors[clampi(g - 1, 0, rank_colors.size() - 1)]


## 선택 직업의 SpriteFrames 경로
func job_frames_path() -> String:
	return "res://assets/sprites/cheese/%s/cheese_%s.tres" % [selected_job, selected_job]


## 선택 직업의 스탯
func job_stats() -> Dictionary:
	return JOB_STATS.get(selected_job, JOB_STATS["base"])


# ============================================================
#  진행 저장 (플레이어 모드 전용) - user://save.json
# ============================================================
var SAVE_PATH: String = "user://qa/act1_smoke_%d.json" % OS.get_process_id() if "--smoke" in OS.get_cmdline_user_args() else "user://save.json"

func save_game() -> void:
	var data := {
		"stage_major": stage_major, "stage_minor": frontier_stage() if replaying else stage_minor,
		"unlocked_jobs": unlocked_jobs, "coins": coins,
		"cleared_stages": cleared_stages,
		"selected_job": selected_job,   # 마지막 장착 직업
		"equipped_grade": equipped_grade,  # 장착 등급
		"owned_grades": owned_grades,   # 보유 (직업×등급) 세트(★등급=별개 장비)
		"inventory": inventory,         # 소모품 보유(상점 구매, 로드맵 4단계)
		"materials": materials,         # 전리품 보유(드랍·매입·제작, 로드맵 4단계)
		"item_slots": item_slots,       # 소모품 슬롯 배치(로드맵 4단계)
		"owned_skills": owned_skills,   # 보유 스킬(로드맵 5단계)
		"equipped_skills": equipped_skills,  # 장착 스킬(로드맵 5단계)
		"owned_companions": owned_companions,    # 보유 동료(로드맵 6단계)
		"equipped_companion": equipped_companion,
		"pearl_favor": pearl_favor,              # 펄 호감도(로드맵 6단계)
		"selected_blessing": selected_blessing,
		"bgm_enabled": bgm_enabled,              # 배경음악 켜짐 여부
		"voice_enabled": voice_enabled,          # NPC 재잘거림 보이스 켜짐 여부
		"story_rewards_claimed": story_rewards_claimed,
		"act1_ending_seen": act1_ending_seen,
		"unlock_pending": unlock_pending, "unlock_seen": unlock_seen,
		"prologue_seen": prologue_seen,          # 프롤로그 봤는지
		"coachmark_seen": coachmark_seen,        # 홈 코치마크 본 항목
		"stage_stars": stage_stars,              # 스테이지 별 최고기록
		"allstar_claimed": allstar_claimed,      # 구간 올스타 보상 지급 플래그
	}
	DirAccess.make_dir_recursive_absolute(SAVE_PATH.get_base_dir())
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) == TYPE_DICTIONARY:
		replaying = false
		stage_major = int(data.get("stage_major", 1))
		stage_minor = clampi(int(data.get("stage_minor", 1)), 1, 20)
		coins = int(data.get("coins", 0))
		bgm_enabled = bool(data.get("bgm_enabled", true))
		voice_enabled = bool(data.get("voice_enabled", true))
		story_rewards_claimed = data.get("story_rewards_claimed",[]) if typeof(data.get("story_rewards_claimed",[]))==TYPE_ARRAY else []
		act1_ending_seen = bool(data.get("act1_ending_seen",false))
		unlock_pending = int(data.get("unlock_pending",0))
		unlock_seen = []
		if typeof(data.get("unlock_seen",[])) == TYPE_ARRAY:
			for stage in data.get("unlock_seen",[]):
				if UNLOCK_STAGES.has(int(stage)):
					unlock_seen.append(int(stage))
		prologue_seen = bool(data.get("prologue_seen", false))
		coachmark_seen = []
		var cms = data.get("coachmark_seen", [])
		if typeof(cms) == TYPE_ARRAY:
			for c in cms:
				coachmark_seen.append(String(c))
		# 별점(마이그레이션: 없으면 빈 값 - 이미 클리어한 판은 best 0에서 재도전으로 갱신, 첫클리어 보상은 받은 것으로 간주)
		stage_stars = {}
		var ss = data.get("stage_stars", {})
		if typeof(ss) == TYPE_DICTIONARY:
			for k in ss:
				stage_stars[String(k)] = int(ss[k])
		allstar_claimed = []
		var ac = data.get("allstar_claimed", [])
		if typeof(ac) == TYPE_ARRAY:
			for a in ac:
				allstar_claimed.append(String(a))
		cleared_stages = []
		var cs = data.get("cleared_stages", [])
		if typeof(cs) == TYPE_ARRAY:
			for s in cs:
				cleared_stages.append(int(s))
		# 해금 직업 복원(옛 세이브엔 없을 수 있음 → 맨몸만으로 시작 후 스테이지로 보강)
		unlocked_jobs = ["base"]
		var uj = data.get("unlocked_jobs", [])
		if typeof(uj) == TYPE_ARRAY:
			for j in uj:
				var js := String(j)
				if not unlocked_jobs.has(js):
					unlocked_jobs.append(js)
		_check_stage_unlocks()   # 도달 스테이지 기준으로 일관성 보강
		# 마지막 출격 직업 복원(해금 안 된 값이면 맨몸으로)
		var sj := String(data.get("selected_job", "base"))
		selected_job = sj if unlocked_jobs.has(sj) else "base"
		# 보유 등급 세트 복원 (없으면 옛 job_level에서 마이그레이션: Lv N → 1..N 보유)
		owned_grades = {"base": [1]}
		var og = data.get("owned_grades", null)
		if typeof(og) == TYPE_DICTIONARY:
			for k in og.keys():
				var arr: Array = []
				if typeof(og[k]) != TYPE_ARRAY or not JOB_STATS.has(String(k)):
					continue
				for g in og[k]:
					var gi := clampi(int(g), 1, 5)
					if not arr.has(gi):
						arr.append(gi)
				arr.sort()
				if arr.size() > 0:
					owned_grades[String(k)] = arr
		else:
			var jl = data.get("job_level", {})
			if typeof(jl) == TYPE_DICTIONARY:
				for k in jl.keys():
					var lv := clampi(int(jl[k]), 1, 5)
					owned_grades[String(k)] = range(1, lv + 1)
		_check_stage_unlocks()
		if not owns_job("base"):
			owned_grades["base"] = [1]
		# 장착 직업이 미보유면 맨몸으로
		if not owns_job(selected_job):
			selected_job = "base"
		equipped_grade = clampi(int(data.get("equipped_grade", maxi(1, top_grade(selected_job)))), 1, 5)
		if not (owned_grades.get(selected_job, []) as Array).has(equipped_grade):
			equipped_grade = maxi(1, top_grade(selected_job))
		# 소모품 보유 복원
		var inv = data.get("inventory", {})
		if typeof(inv) == TYPE_DICTIONARY:
			for k in inventory.keys():
				inventory[k] = maxi(0, int(inv.get(k, 0)))
		# 전리품 보유 복원
		materials = {}
		var mat = data.get("materials", {})
		if typeof(mat) == TYPE_DICTIONARY:
			for k in mat.keys():
				if MATERIALS.has(k):
					materials[k] = maxi(0, int(mat[k]))
		# 소모품 슬롯 복원
		var slots = data.get("item_slots", [])
		if typeof(slots) == TYPE_ARRAY:
			for i in range(3):
				var v := String(slots[i]) if i < slots.size() else ""
				item_slots[i] = v if CONSUMABLES.has(v) else ""
		# 스킬 보유·장착 복원
		owned_skills = []
		var osk = data.get("owned_skills", [])
		if typeof(osk) == TYPE_ARRAY:
			for s in osk:
				if SKILLS.has(String(s)) and not owned_skills.has(String(s)):
					owned_skills.append(String(s))
		equipped_skills = {"sheriff": [], "maid": [], "jazz": []}
		var esk = data.get("equipped_skills", {})
		if typeof(esk) == TYPE_DICTIONARY:
			for j in equipped_skills.keys():
				var arr = esk.get(j, [])
				if typeof(arr) == TYPE_ARRAY:
					for s in arr:
						var sid := String(s)
						if SKILLS.has(sid) and SKILLS[sid]["job"] == j and owned_skills.has(sid):
							equipped_skills[j].append(sid)
		# 동료 복원(로드맵 6단계)
		owned_companions = []
		var ocp = data.get("owned_companions", [])
		if typeof(ocp) == TYPE_ARRAY:
			for c in ocp:
				if COMPANIONS.has(String(c)) and not owned_companions.has(String(c)):
					owned_companions.append(String(c))
		var ec := String(data.get("equipped_companion", ""))
		equipped_companion = ec if owned_companions.has(ec) else ""
		# 펄 호감도·축복 복원(로드맵 6단계)
		pearl_favor = maxi(0, int(data.get("pearl_favor", 0)))
		var sbl := String(data.get("selected_blessing", ""))
		selected_blessing = sbl if BLESSINGS.has(sbl) else ""

func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	reset_progress()
	coins = 0


func claim_pearl_intro() -> void:
	if story_rewards_claimed.has("pearl_pebble"):
		return
	if mat_count("gem_pebble") > 0:
		donate_gem("gem_pebble")
	story_rewards_claimed.append("pearl_pebble")
	if mode != "dev":
		save_game()
