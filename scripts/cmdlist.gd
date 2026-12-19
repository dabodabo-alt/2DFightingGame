extends RefCounted
## COMMAND LIST: a paged table of special moves, supers, techniques and common systems,
## opened from the training settings menu. Commands are written in numpad notation (ASCII, so they
## read the same in every language); names and descriptions follow the language setting (Loc.lang:
## 0 English, 1 Japanese, 2 Korean, 3 Chinese). Move names come from the character data via Loc.t().

const Loc = preload("res://scripts/loc.gd")
const OUTLINE := Color(0.1, 0.06, 0.13)

var open := false
var page := 0

# ---------------------------------------------------------------- text

## Per language: [English, Japanese, Korean, Chinese]
const UI := {
	"title": ["COMMAND LIST", "コマンド表", "커맨드 리스트", "出招表"],
	"moves_of": ["%s - MOVES", "%s の技", "%s 기술", "%s 的招式"],
	"basic": ["COMMON SYSTEMS 1 - BASICS", "共通システム 1 - 基本", "공통 시스템 1 - 기본", "通用系统 1 - 基础"],
	"adv": ["COMMON SYSTEMS 2 - ADVANCED", "共通システム 2 - 応用", "공통 시스템 2 - 응용", "通用系统 2 - 进阶"],
	"col_cmd": ["COMMAND", "コマンド", "커맨드", "指令"],
	"col_name": ["NAME", "名前", "이름", "名称"],
	"col_desc": ["DESCRIPTION", "説明", "설명", "说明"],
	"legend": ["ARROWS: FACING RIGHT (MIRRORED WHEN FACING LEFT)   N = NEUTRAL",
		"矢印は右向きのときの方向（左向きのときは左右が逆）　N＝ニュートラル（方向を入れない）",
		"화살표는 오른쪽을 볼 때의 방향(왼쪽을 볼 때는 좌우 반대)  N=뉴트럴(방향 입력 없음)",
		"箭头为面向右时的方向（面向左时左右相反）  N＝中立（不按方向）"],
	"help": ["A/D: PAGE    ESC / J: CLOSE", "A/D: ページ    ESC / J: 閉じる", "A/D: 페이지    ESC / J: 닫기", "A/D: 翻页    ESC / J: 关闭"],
}

## Character page rows: [command, name (or a key starting with "@" for the character's move name), description]
## Descriptions per language.
const CHAR_ROWS := [
	["236+P", "@fb_name", [
		"Fireball. L = slow shot, small recovery / H = fast shot",
		"飛び道具。弱=弾が遅く隙が小さい／強=弾が速い",
		"장풍. 약=느린 탄·짧은 경직 / 강=빠른 탄",
		"飞行道具。轻=弹速慢·硬直小 / 重=弹速快"]],
	["623+P", "@up_name", [
		"Invincible anti-air uppercut. H jumps highest, longest invincibility",
		"無敵つき対空技。強ほど高く跳び、無敵が長い",
		"무적 대공기. 강일수록 높이 뛰고 무적이 길다",
		"带无敌的对空技。越重跳得越高、无敌越长"]],
	["636+P / 63236+P", "", [
		"Also accepted for the uppercut (easier input)",
		"対空技はこの入力でも出る（入れやすい簡易入力）",
		"대공기는 이 입력으로도 나간다(쉬운 입력)",
		"对空技也可用此指令发出（简易输入）"]],
	["236236+P", "@super_name", [
		"Super (2 stocks = MAX). Invincible frames 1-8, 25 damage",
		"超必殺技（ゲージ2本＝MAX）。出始め8F無敵、ダメージ25",
		"초필살기(게이지 2개 = MAX). 시작 8F 무적, 데미지 25",
		"超必杀技（2格=满）。前8帧无敌，伤害25"]],
	["236236+K", "@super2_name", [
		"Level 1 super (1 stock). Invincible rising uppercut, 20 damage",
		"Lv1超必殺技（ゲージ1本）。無敵つきの昇る対空技、ダメージ20",
		"Lv1 초필살기(게이지 1개). 무적 상승 대공기, 데미지 20",
		"Lv1超必杀技（1格）。带无敌的上升对空技，伤害20"]],
	[["P STRENGTH", "Pの強さ", "P의 강도", "拳的强度"], "", [
		"Specials change with the punch used (L / M / H)",
		"必殺技は押したパンチの強さ（弱・中・強）で性能が変わる",
		"필살기는 누른 펀치의 강도(약·중·강)로 성능이 바뀐다",
		"必杀技性能随所按拳的强度（轻·中·重）变化"]],
	["2LK > 2LP", "", [
		"Special chain: cr.LK cancels into cr.LP on hit or block",
		"特別チェーン：しゃがみ弱Kはしゃがみ弱Pでキャンセルできる",
		"특수 체인: 앉아 약K를 앉아 약P로 캔슬 가능",
		"特殊连段：蹲轻脚可用蹲轻拳取消"]],
	[["NORMAL > SPECIAL", "通常技 > 必殺技", "통상기 > 필살기", "普通技 > 必杀技"], "", [
		"Any grounded normal cancels into a special on hit or block",
		"地上の通常技は、ヒット・ガード時に必殺技でキャンセルできる",
		"지상 통상기는 히트·가드 시 필살기로 캔슬 가능",
		"地面普通技命中·被防时可用必杀技取消"]],
	["2LK>2LP>LP>623P", "", [
		"Basic 4-hit combo (st.LP is a link: press a little early)",
		"基本の4ヒットコンボ（立ち弱Pは目押し。少し早めに押す）",
		"기본 4히트 콤보(서서 약P는 눈대중. 조금 빨리 누른다)",
		"基础4段连击（站轻拳为目押，稍早按下）"]],
]

const BASIC_ROWS := [
	["4 / 1", ["GUARD", "ガード", "가드", "防御"], [
		"High: either. Overhead: back (standing). Low: down-back",
		"上段は両方で、中段は後ろ（立ち）、下段は後ろ斜め下で防ぐ",
		"상단은 둘 다, 중단은 뒤(서서), 하단은 뒤아래로 막는다",
		"上段皆可，中段用后（站立），下段用后下防御"]],
	[["4 / 1 JUST IN TIME", "直前に 4 / 1", "직전에 4 / 1", "命中前 4 / 1"], ["JUST GUARD", "ジャストガード", "저스트 가드", "精准防御"], [
		"Press back within 5F before impact: no chip, SUB gauge +12",
		"当たる直前5F以内に後ろを入れる。削りなし・硬直短い・SUB+12",
		"맞기 직전 5F 안에 뒤를 입력. 깎임 없음·경직 짧음·SUB+12",
		"命中前5帧内按后。无削血·硬直短·SUB+12"]],
	["6+MP", ["OVERHEAD", "中段攻撃", "중단 공격", "中段攻击"], [
		"Beats crouching guard. Slow (20F), can't be cancelled",
		"しゃがみガードを崩す。発生20Fと遅く、キャンセル不可",
		"앉아 가드를 무너뜨린다. 발생 20F로 느리고 캔슬 불가",
		"破蹲防。发生20帧较慢，不可取消"]],
	["LP+LK", ["THROW", "投げ", "잡기", "投技"], [
		"Up close. Beats guard, 12 dmg, no tech-roll knockdown",
		"近くで。ガード不能、ダメージ12、受け身不可ダウン",
		"가까이서. 가드 불가, 데미지 12, 낙법 불가 다운",
		"近身使用。无法防御，伤害12，不可受身倒地"]],
	["4+LP+LK", ["BACK THROW", "後ろ投げ", "뒤 잡기", "后投"], [
		"Throws the opponent behind you (escape the corner)",
		"相手を自分の後ろへ投げる（画面端の入れ替えに）",
		"상대를 뒤로 던진다(화면 끝 위치 교체에)",
		"把对手投向身后（用于版边换位）"]],
	["LP+LK", ["THROW TECH", "投げ抜け", "잡기 풀기", "拆投"], [
		"Press within 7 frames of being grabbed: no damage",
		"つかまれてから7F以内に押すと抜けられる（ダメージなし）",
		"잡힌 뒤 7F 이내에 누르면 풀린다(데미지 없음)",
		"被抓后7帧内按下即可拆投（无伤害）"]],
	["66", ["FORWARD DASH", "前ステップ", "앞 대시", "前冲"], [
		"Quick step forward (about 44)",
		"すばやく前へ踏み込む（約44）",
		"빠르게 앞으로 이동(약 44)",
		"快速向前移动（约44）"]],
	["44", ["BACKSTEP", "バックステップ", "백스텝", "后撤步"], [
		"Steps back (about 46). Frames 1-6 strike/throw invincible",
		"後ろへ下がる（約46）。出始め6Fは打撃・投げ無敵",
		"뒤로 물러난다(약 46). 시작 6F 타격·잡기 무적",
		"向后退（约46）。前6帧对打击·投技无敌"]],
	["7 / 8 / 9", ["JUMP", "ジャンプ", "점프", "跳跃"], [
		"Leaves the ground on frame 5 (frames 1-4 can't guard)",
		"5F目に跳ぶ。1〜4Fの予備動作中はガードできない",
		"5F째에 뛴다. 1~4F 준비 동작 중에는 가드 불가",
		"第5帧离地。1~4帧准备动作中无法防御"]],
	["2", ["CROUCH", "しゃがみ", "앉기", "下蹲"], [
		"Ducks under high attacks like st.LP",
		"立ち弱Pなど高い位置の攻撃をくぐれる",
		"서서 약P 등 높은 공격을 피할 수 있다",
		"可躲过站轻拳等高位攻击"]],
]

const ADV_ROWS := [
	[["6/3/9 + HP+HK", "6 / 3 / 9 + 強P+強K", "6 / 3 / 9 + 강P+강K", "6 / 3 / 9 + 重拳+重脚"], ["RESET STRIKE", "リセットストライク", "리셋 스트라이크", "重置冲击"], [
		"Press or hold. SUB x1, in block stun / while down. Strike-inv., no dmg, KD",
		"同時押しか長押し。SUB1本。ガード中・ダウン中に。打撃無敵、ダメージなしでダウン",
		"동시 또는 길게. SUB 1개. 가드 중·다운 중. 타격 무적, 데미지 없이 다운",
		"同按或长按。SUB 1格。防御中·倒地中。打击无敌，无伤害击倒"]],
	[["4 / 6 + MP+MK", "4 / 6 + 中P+中K", "4 / 6 + 중P+중K", "4 / 6 + 中拳+中脚"], ["PHANTOM STEP", "ファントムステップ", "팬텀 스텝", "幻影步"], [
		"SUB x2, neutral. 6 = forward, 4 = back. 4F startup, invincible while moving, passes through",
		"SUB2本。通常時に。6で前、4で後ろ。発生4F、移動中は完全無敵で相手をすり抜ける",
		"SUB 2개. 평상시. 6은 앞, 4는 뒤. 발생 4F, 이동 중 완전 무적, 상대를 통과",
		"SUB 2格。通常时。6前进，4后退。发生4帧，移动中完全无敌，可穿过对手"]],
	[["5/4/2 + HP+HK", "5 / 4 / 2 + 強P+強K", "5 / 4 / 2 + 강P+강K", "5 / 4 / 2 + 重拳+重脚"], ["TIME STOP", "タイムストップ", "타임 스톱", "时间停止"], [
		"SUB x3. Any dir. but forward. Neutral / cancel on contact. Stops foe 1 sec",
		"SUB3本。前以外の方向で。通常時・技が当たった後のキャンセルで。相手を1秒止める",
		"SUB 3개. 앞 이외의 방향. 평상시·기 적중 후 캔슬. 상대를 1초 정지",
		"SUB 3格。前以外方向。通常时·命中后取消。让对手停止1秒"]],
	[["5/2 + TWO BTNS", "5 / 2 + ボタン２つ", "5 / 2 + 버튼 두 개", "5 / 2 + 两个键"], ["QUICK RISE", "その場受け身", "제자리 낙법", "原地受身"], [
		"Any 2 of P/K (not HP+HK), 16F before to 14F after landing",
		"P・Kのどれか2つ同時押し（強P+強Kを除く）。着地の16F前〜着地後14F",
		"P·K 중 아무 2개 동시(강P+강K 제외). 착지 16F 전~착지 후 14F",
		"任意两个P/K同按（重拳+重脚除外）。落地前16帧~落地后14帧"]],
	[["4/1 + TWO BTNS", "4 / 1 + ボタン２つ", "4 / 1 + 버튼 두 개", "4 / 1 + 两个键"], ["BACK RISE", "後ろ受け身", "뒤 낙법", "后滚受身"], [
		"Rolls back about 60",
		"後転で約60下がって起きる",
		"뒤구르기로 약 60 물러나며 일어난다",
		"向后滚约60后起身"]],
	[["6/3 + TWO BTNS", "6 / 3 + ボタン２つ", "6 / 3 + 버튼 두 개", "6 / 3 + 两个键"], ["FORWARD RISE", "前受け身", "앞 낙법", "前滚受身"], [
		"Rolls forward about 70, past a nearby opponent",
		"前転で約70進み、近くの相手の向こう側へ抜ける",
		"앞구르기로 약 70 이동, 가까운 상대 너머로 빠진다",
		"向前滚约70，可穿过附近对手"]],
	["-", ["NO TECH", "受け身不可", "낙법 불가", "不可受身"], [
		"After throws, supers, special-counter cr.HK",
		"投げ・超必殺技・スペシャルカウンターのしゃがみ強Kのあと",
		"잡기·초필살기·스페셜 카운터 앉아 강K 후",
		"被投、超必杀、特殊反击蹲重脚后"]],
	[["44 VS FWD ROLL", "前転に 44", "앞구르기에 44", "对前滚 44"], ["ROLL CATCH", "ロールキャッチ", "롤 캐치", "滚身捕捉"], [
		"Backstep as they start a forward rise: about +29",
		"相手の前受け身の出始めにバックステップ。約+29の大幅有利",
		"상대 앞 낙법 시작에 백스텝. 약 +29 큰 유리",
		"对手前滚开始时后撤步，约+29大幅有利"]],
	[["HIT ITS STARTUP", "出始めに当てる", "발생 중 맞히기", "发生时命中"], ["COUNTER", "カウンター", "카운터", "反击"], [
		"Hit a move before/while it is active: +2 stun, x1.2 dmg",
		"相手の技の出始め〜持続に当てる：のけぞり+2F・1.2倍",
		"상대 기술 발생~지속에 맞힘: 경직 +2F·1.2배",
		"在对手招式发生~持续时命中：硬直+2F·1.2倍"]],
	[["HIT ITS RECOVERY", "硬直に当てる", "경직 중 맞히기", "硬直时命中"], ["SP COUNTER", "スペシャルカウンター", "스페셜 카운터", "特殊反击"], [
		"Hit during recovery: +4 stun, x1.2 dmg, +5 gauge",
		"技の硬直中に当てる：のけぞり+4F・1.2倍・ゲージ+5",
		"기술 경직 중에 맞힘: 경직 +4F·1.2배·게이지 +5",
		"在招式硬直中命中：硬直+4帧·1.2倍·能量+5"]],
	[["NORMAL VS AIR", "空中に通常技", "공중에 통상기", "空中普通技"], ["AIR RESET", "エアリセット", "에어 리셋", "空中重置"], [
		"Normals vs airborne: they recover and land (no knockdown)",
		"空中の相手に通常技：ダウンせず空中で立て直して着地",
		"공중 상대에 통상기: 다운 없이 자세를 고쳐 착지",
		"普通技打空中对手：不倒地，空中调整后落地"]],
	[["SPECIAL VS AIR", "空中に必殺技", "공중에 필살기", "空中必杀技"], ["AIR KNOCKDOWN", "空中ダウン", "공중 다운", "空中击倒"], [
		"Specials / supers vs airborne knock down",
		"空中の相手に必殺技・超必殺技：ダウンを奪う",
		"공중 상대에 필살기·초필살기: 다운시킨다",
		"必杀技·超必杀打空中对手：可击倒"]],
	[["J.MK OVER THEM", "相手の真上でジャンプ中K", "상대 바로 위에서 점프 중K", "对手正上方跳中脚"], ["CROSS-UP", "めくり", "크로스업", "逆向攻击"], [
		"Hits from behind: they must guard the other way",
		"背中側に当たる。ガードは逆方向（見た目の後ろ）に入れる",
		"등 뒤에 맞는다. 가드는 반대 방향으로 넣어야 한다",
		"从背后命中，对手须向反方向防御"]],
	["-", ["COMBO ASSIST", "コンボ補助", "콤보 보조", "连段辅助"], [
		"On hit: +1 stun for normals, shorter pushback",
		"ヒット時のみ：通常技ののけぞり+1F、押し戻し短め",
		"히트 시만: 통상기 경직 +1F, 밀림 짧게",
		"仅命中时：普通技硬直+1帧，击退距离较短"]],
]


func _ui(key: String) -> String:
	return str(UI[key][clampi(Loc.lang, 0, 3)])


func _cell(v) -> String:
	return _pick(v) if v is Array else str(v)


func _pick(arr: Array) -> String:
	return str(arr[clampi(Loc.lang, 0, arr.size() - 1)])


const PAGE_ROWS := 10   # rows that fit on one page; longer system lists continue on the next page


## [title key, rows, part] for each system page (long lists are split over several pages).
func _sys_pages() -> Array:
	var out: Array = []
	for src in [["basic", BASIC_ROWS], ["adv", ADV_ROWS]]:
		var rows: Array = src[1]
		var parts := int(ceil(rows.size() / float(PAGE_ROWS)))
		for k in parts:
			out.append([src[0], rows.slice(k * PAGE_ROWS, (k + 1) * PAGE_ROWS), k, parts])
	return out


func page_count() -> int:
	return 2 + _sys_pages().size()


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
	# page tabs
	var sub := ""
	var rows: Array = []
	match page:
		0:
			sub = _ui("moves_of") % str(p1_data.get("name", "P1"))
			rows = _char_rows(p1_data)
		1:
			sub = _ui("moves_of") % str(dummy_data.get("name", "DUMMY"))
			rows = _char_rows(dummy_data)
		_:
			var sp: Array = _sys_pages()[page - 2]
			sub = _ui(str(sp[0]))
			if int(sp[3]) > 1:
				sub += " (%d/%d)" % [int(sp[2]) + 1, int(sp[3])]
			rows = _sys_rows(sp[1])
	Loc.draw_centered(ci, W / 2.0, 30, "< %s  (%d/%d) >" % [sub, page + 1, page_count()], 1, Color(1, 0.85, 0.4), OUTLINE)
	# columns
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
	for i in rows.size():
		var r: Array = rows[i]
		if i % 2 == 0:
			ci.draw_rect(Rect2(box.position.x + 6, y - 3, box.size.x - 12, row_h), Color(1, 1, 1, 0.04))
		_draw_cmd(ci, Vector2(x_cmd, y), str(r[0]), Color(1, 0.92, 0.45))
		Loc.draw_text(ci, Vector2(x_name, y), str(r[1]), 1, Color(1, 1, 1), OUTLINE)
		_draw_wrapped(ci, Vector2(x_desc, y), str(r[2]), box.end.x - 8 - x_desc, Color(0.85, 0.85, 0.92))
		y += row_h
	Loc.draw_centered(ci, W / 2.0, H - 30, _ui("legend"), 1, Color(0.7, 0.7, 0.78), OUTLINE)
	Loc.draw_centered(ci, W / 2.0, H - 19, _ui("help"), 1, Color(0.85, 0.85, 0.85), OUTLINE)


func _char_rows(d: Dictionary) -> Array:
	var out: Array = []
	for r in CHAR_ROWS:
		var nm := str(r[1])
		if nm.begins_with("@"):
			nm = Loc.t(str(d.get(nm.substr(1), "")))
		out.append([_cell(r[0]), nm, _pick(r[2])])
	return out


func _sys_rows(src: Array) -> Array:
	var out: Array = []
	for r in src:
		out.append([_cell(r[0]), _pick(r[1]), _pick(r[2])])
	return out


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
