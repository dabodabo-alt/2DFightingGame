extends RefCounted
## COMMAND LIST, opened from the training settings menu. Two pages:
##   0: the moves of both characters side by side (unique attacks, specials, supers), command + name only
##   1: common system techniques (throws, steps, tech rolls, SUB gauge moves) with a one-line note
## Commands are written in numpad notation (ASCII, so they read the same in every language); names and
## notes follow the language setting (Loc.lang: 0 English, 1 Japanese, 2 Korean, 3 Chinese).
## Move names come from the character data via Loc.t().

const Loc = preload("res://scripts/loc.gd")
const OUTLINE := Color(0.1, 0.06, 0.13)

var open := false
var page := 0

# ---------------------------------------------------------------- text

## Per language: [English, Japanese, Korean, Chinese]
const UI := {
	"title": ["COMMAND LIST", "コマンド表", "커맨드 리스트", "出招表"],
	"moves": ["CHARACTER MOVES", "キャラクターの技", "캐릭터 기술", "角色招式"],
	"system": ["COMMON SYSTEMS", "共通システム", "공통 시스템", "通用系统"],
	"you": ["YOU", "自分", "자신", "自己"],
	"opp": ["OPPONENT", "相手", "상대", "对手"],
	"unique": ["UNIQUE ATTACK", "特殊技", "특수기", "特殊技"],
	"special": ["SPECIAL MOVES", "必殺技", "필살기", "必杀技"],
	"supers": ["SUPER ARTS", "超必殺技", "초필살기", "超必杀技"],
	"stock": ["%d STOCK", "ゲージ%d本", "게이지 %d개", "能量%d格"],
	"col_cmd": ["COMMAND", "コマンド", "커맨드", "指令"],
	"col_name": ["NAME", "名前", "이름", "名称"],
	"col_desc": ["DESCRIPTION", "説明", "설명", "说明"],
	"legend": ["ARROWS: FACING RIGHT (MIRRORED WHEN FACING LEFT)   N = NEUTRAL",
		"矢印は右向きのときの方向（左向きのときは左右が逆）　N＝ニュートラル（方向を入れない）",
		"화살표는 오른쪽을 볼 때의 방향(왼쪽을 볼 때는 좌우 반대)  N=뉴트럴(방향 입력 없음)",
		"箭头为面向右时的方向（面向左时左右相反）  N＝中立（不按方向）"],
	"help": ["A/D: PAGE    ESC / J: CLOSE", "A/D: ページ    ESC / J: 閉じる", "A/D: 페이지    ESC / J: 닫기", "A/D: 翻页    ESC / J: 关闭"],
}

## Character page: [section key, command, name (a key starting with "@" is the character's move name),
## power gauge stocks (0 = none)]
const CHAR_ROWS := [
	["unique", ["6+MP", "6+中P", "6+중P", "6+中拳"], ["OVERHEAD", "中段攻撃", "중단 공격", "中段攻击"], 0],
	["special", "236+P", "@fb_name", 0],
	["special", "623+P", "@up_name", 0],
	["supers", "236236+P", "@super_name", 2],
	["supers", "236236+K", "@super2_name", 1],
]

const KINTANA_ROWS := [
	["unique", ["6+MP", "6+中P", "6+중P", "6+中拳"], ["OVERHEAD", "中段攻撃", "중단 공격", "中段攻击"], 0],
	["special", "236+P", "@fb_name", 0],
	["special", ["RUSH > K", "突進中に K", "돌진 중 K", "突进中 K"], ["RUSH STOP", "突進を途中で止める", "돌진 멈춤", "突进急停"], 0],
	["special", "236+K", "@slide_name", 0],
	["special", "623+P", "@up_name", 0],
	["special", "214+K", "@flip_name", 0],
	["supers", "236236+P", "@super_name", 2],
	["supers", "236236+K", "@super2_name", 1],
]
const OWN_ROWS := {"kintana": KINTANA_ROWS}   # by chars[c]["cmds"]; everyone else uses CHAR_ROWS

## System page: [command, name, one-line note]
const SYS_ROWS := [
	["LP+LK", ["THROW", "投げ", "잡기", "投技"], [
		"Grab up close. Can't be guarded",
		"近くの相手をつかむ。ガードできない",
		"가까운 상대를 잡는다. 가드 불가",
		"抓住近身对手。无法防御"]],
	["4+LP+LK", ["BACK THROW", "後ろ投げ", "뒤 잡기", "后投"], [
		"Throws the opponent behind you",
		"相手を自分の後ろへ投げる",
		"상대를 뒤로 던진다",
		"把对手投向身后"]],
	["LP+LK", ["THROW TECH", "投げ抜け", "잡기 풀기", "拆投"], [
		"Press right after being grabbed",
		"つかまれた直後に押すと抜けられる",
		"잡힌 직후에 누르면 풀린다",
		"被抓后立刻按下即可拆投"]],
	[["4 / 1 TIMED", "直前に 4 / 1", "직전에 4 / 1", "命中前 4 / 1"], ["JUST GUARD", "ジャストガード", "저스트 가드", "精准防御"], [
		"Guard just before a hit: no chip, +SUB",
		"当たる直前にガード。削りなし、SUBゲージが溜まる",
		"맞기 직전에 가드. 깎임 없음, SUB 게이지 증가",
		"命中前一刻防御。无削血，SUB能量增加"]],
	["66", ["FORWARD DASH", "前ステップ", "앞 대시", "前冲"], [
		"Quick step forward",
		"すばやく前へ踏み込む",
		"빠르게 앞으로 이동",
		"快速向前移动"]],
	["44", ["BACKSTEP", "バックステップ", "백스텝", "后撤步"], [
		"Step back. Invincible at the start",
		"後ろへ下がる。出始めは無敵",
		"뒤로 물러난다. 시작 부분 무적",
		"向后退。起始无敌"]],
	[["TWO BTNS", "着地時にボタン２つ", "착지 때 버튼 두 개", "落地时两个键"], ["TECH ROLL", "受け身", "낙법", "受身"], [
		"Roll back, rise in place or roll forward",
		"後ろ・ニュートラル・前で、後転・その場・前転",
		"뒤·뉴트럴·앞으로 뒤구르기·제자리·앞구르기",
		"后·中立·前分别为后滚·原地·前滚"]],
	[["HP+HK", "強P+強K", "강P+강K", "重拳+重脚"], ["RESET STRIKE", "リセットストライク", "리셋 스트라이크", "重置冲击"], [
		"SUB x1. Blows them away from guard/wakeup",
		"SUB1本。ガード中・起き上がりに相手を吹き飛ばす",
		"SUB 1개. 가드 중·기상 시 상대를 날려 보낸다",
		"SUB 1格。防御中·起身时击飞对手"]],
	[["4 / 6 + MP+MK", "4 / 6 + 中P+中K", "4 / 6 + 중P+중K", "4 / 6 + 中拳+中脚"], ["PHANTOM STEP", "ファントムステップ", "팬텀 스텝", "幻影步"], [
		"SUB x2. Invincible step, passes through",
		"SUB2本。無敵で前後に移動し、相手をすり抜ける",
		"SUB 2개. 무적으로 앞뒤 이동, 상대를 통과",
		"SUB 2格。无敌前后移动，可穿过对手"]],
	[["22 + HP+HK", "2 2 + 強P+強K", "2 2 + 강P+강K", "2 2 + 重拳+重脚"], ["TIME STOP", "タイムストップ", "타임 스톱", "时间停止"], [
		"SUB x3. Stops the opponent for 1 second",
		"SUB3本。相手の時間を1秒止める",
		"SUB 3개. 상대를 1초 정지",
		"SUB 3格。让对手停止1秒"]],
]


func _ui(key: String) -> String:
	return str(UI[key][clampi(Loc.lang, 0, 3)])


func _cell(v) -> String:
	return _pick(v) if v is Array else str(v)


func _pick(arr: Array) -> String:
	return str(arr[clampi(Loc.lang, 0, arr.size() - 1)])


const CHAR_H := 166.0   # height of one character column on page 0


func page_count() -> int:
	return 2


# ---------------------------------------------------------------- input

## Returns true while the list stays open.
func update(inp: Dictionary, close_pressed: bool) -> bool:
	if inp["left"]:
		page = (page + page_count() - 1) % page_count()
	if inp["right"]:
		page = (page + 1) % page_count()
	if close_pressed or inp["p"]:
		open = false
	return open


# ---------------------------------------------------------------- drawing

func draw(ci: CanvasItem, W: float, H: float, p1_data: Dictionary, dummy_data: Dictionary) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	var box := Rect2(8, 6, W - 16, H - 12)
	ci.draw_rect(box.grow(2), OUTLINE)
	ci.draw_rect(box.grow(1), Color(0.45, 0.38, 0.6))
	ci.draw_rect(box, Color(0.08, 0.05, 0.14, 0.96))
	Loc.draw_centered(ci, W / 2.0, 11, _ui("title"), 2, Color.WHITE, OUTLINE, [])
	var sub := _ui("moves") if page == 0 else _ui("system")
	Loc.draw_centered(ci, W / 2.0, 30, "< %s  (%d/%d) >" % [sub, page + 1, page_count()], 1, Color(1, 0.85, 0.4), OUTLINE)
	if page == 0:
		var half := (box.size.x - 18) / 2.0
		_draw_char(ci, Rect2(box.position.x + 6, 44, half, CHAR_H), p1_data, _ui("you"))
		_draw_char(ci, Rect2(box.position.x + 12 + half, 44, half, CHAR_H), dummy_data, _ui("opp"))
	else:
		_draw_system(ci, box)
	Loc.draw_centered(ci, W / 2.0, H - 30, _ui("legend"), 1, Color(0.7, 0.7, 0.78), OUTLINE)
	Loc.draw_centered(ci, W / 2.0, H - 19, _ui("help"), 1, Color(0.85, 0.85, 0.85), OUTLINE)


## One character's column: header (side + name), then each section with command / name / gauge.
func _draw_char(ci: CanvasItem, r: Rect2, d: Dictionary, side: String) -> void:
	ci.draw_rect(r, Color(1, 1, 1, 0.03))
	var x := r.position.x + 6
	var y := r.position.y + 4
	Loc.draw_text(ci, Vector2(x, y), side, 1, Color(0.6, 0.75, 1.0), OUTLINE)
	Loc.draw_text(ci, Vector2(x + Loc.text_width(side) + 8, y), str(d.get("name", "")), 1, Color.WHITE, OUTLINE)
	ci.draw_rect(Rect2(r.position.x + 2, y + 11, r.size.x - 4, 0.5), Color(0.45, 0.38, 0.6))
	y += 18.0
	var x_name := x + 84
	var section := ""
	for row in OWN_ROWS.get(d.get("cmds", ""), CHAR_ROWS):
		if str(row[0]) != section:
			section = str(row[0])
			if y > r.position.y + 25:
				y += 4.0
			Loc.draw_text(ci, Vector2(x, y), _ui(section), 1, Color(1, 0.6, 0.45), OUTLINE)
			y += 12.0
		_draw_cmd(ci, Vector2(x + 4, y), _cell(row[1]), Color(1, 0.92, 0.45))
		var nm = row[2]
		var name := _pick(nm) if nm is Array else Loc.t(str(d.get(str(nm).substr(1), "")))
		Loc.draw_text(ci, Vector2(x_name, y), name, 1, Color.WHITE, OUTLINE)
		if int(row[3]) > 0:
			var st := _ui("stock") % int(row[3])
			Loc.draw_text(ci, Vector2(r.end.x - 6 - Loc.text_width(st), y), st, 1, Color(0.7, 0.7, 0.78), OUTLINE)
		y += 12.0


func _draw_system(ci: CanvasItem, box: Rect2) -> void:
	var x_cmd := box.position.x + 8
	var x_name := box.position.x + 112
	var x_desc := box.position.x + 202
	var y := 44.0
	var head := Color(0.6, 0.75, 1.0)
	Loc.draw_text(ci, Vector2(x_cmd, y), _ui("col_cmd"), 1, head, OUTLINE)
	Loc.draw_text(ci, Vector2(x_name, y), _ui("col_name"), 1, head, OUTLINE)
	Loc.draw_text(ci, Vector2(x_desc, y), _ui("col_desc"), 1, head, OUTLINE)
	ci.draw_rect(Rect2(box.position.x + 6, y + 10, box.size.x - 12, 0.5), Color(0.45, 0.38, 0.6))
	y += 15.0
	var row_h := 17.5
	for i in SYS_ROWS.size():
		var r: Array = SYS_ROWS[i]
		if i % 2 == 0:
			ci.draw_rect(Rect2(box.position.x + 6, y - 3, box.size.x - 12, row_h), Color(1, 1, 1, 0.04))
		_draw_cmd(ci, Vector2(x_cmd, y), _cell(r[0]), Color(1, 0.92, 0.45))
		Loc.draw_text(ci, Vector2(x_name, y), _pick(r[1]), 1, Color(1, 1, 1), OUTLINE)
		_draw_wrapped(ci, Vector2(x_desc, y), _pick(r[2]), box.end.x - 8 - x_desc, Color(0.85, 0.85, 0.92))
		y += row_h


## Command cell: the data is written in numpad digits; each digit 1-9 is drawn as an arrow
## (facing right: 4 = ←, 6 = →, 2 = ↓, 3 = ↘ ...), 5 as "N" (neutral). Other text is drawn as is.
## (Command cells must not contain other numbers; use full-width digits such as "２" for counts.)
func _draw_cmd(ci: CanvasItem, pos: Vector2, text: String, col: Color) -> void:
	var x := pos.x
	var chunk := ""
	for ch in text:
		if ch >= "1" and ch <= "9":
			if chunk != "":
				Loc.draw_text(ci, Vector2(x, pos.y), chunk, 1, col, OUTLINE)
				x += Loc.text_width(chunk) + 1.0
				chunk = ""
			if ch == "5":
				Loc.draw_text(ci, Vector2(x, pos.y), "N", 1, col, OUTLINE)
				x += Loc.text_width("N") + 1.0
			else:
				_draw_arrow(ci, Vector2(x, pos.y), int(ch), col)
				x += 9.0
		else:
			chunk += ch
	if chunk != "":
		Loc.draw_text(ci, Vector2(x, pos.y), chunk, 1, col, OUTLINE)


## One direction arrow in an 8 x 8 box (top-left at pos), numpad direction d (facing right).
func _draw_arrow(ci: CanvasItem, pos: Vector2, d: int, col: Color) -> void:
	var dx := -1.0 if d in [1, 4, 7] else (1.0 if d in [3, 6, 9] else 0.0)
	var dy := 1.0 if d in [1, 2, 3] else (-1.0 if d in [7, 8, 9] else 0.0)
	var v := Vector2(dx, dy).normalized()
	var n := Vector2(-v.y, v.x)
	var c := pos + Vector2(4, 3.5)
	var tail := c - v * 3.6
	var neck := c + v * 0.4
	var tip := c + v * 4.0
	var head := PackedVector2Array([tip, neck + n * 2.9, neck - n * 2.9])
	# outline, then fill
	ci.draw_line(tail, neck, OUTLINE, 3.4)
	ci.draw_colored_polygon(PackedVector2Array([tip + v * 1.0, neck + n * 3.9 - v * 0.7, neck - n * 3.9 - v * 0.7]), OUTLINE)
	ci.draw_line(tail, neck + v * 0.3, col, 1.6)
	ci.draw_colored_polygon(head, col)


## Draws text in up to two lines, breaking at a space (or anywhere for CJK) to fit max_w.
func _draw_wrapped(ci: CanvasItem, pos: Vector2, text: String, max_w: float, col: Color) -> void:
	if Loc.text_width(text) <= max_w:
		Loc.draw_text(ci, pos, text, 1, col, OUTLINE)
		return
	var cut := text.length()
	while cut > 1 and Loc.text_width(text.substr(0, cut)) > max_w:
		cut -= 1
	var sp := text.rfind(" ", cut)
	if sp > cut / 2:
		cut = sp
	Loc.draw_text(ci, pos, text.substr(0, cut).strip_edges(), 1, col, OUTLINE)
	Loc.draw_text(ci, pos + Vector2(0, 8), text.substr(cut).strip_edges(), 1, col, OUTLINE)
