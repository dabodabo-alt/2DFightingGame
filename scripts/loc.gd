extends RefCounted
## Language setting (English / Japanese / Korean / Chinese) and text drawing.
## Strings are keyed by their English text; English (and any ASCII-only text) is drawn with the pixel font,
## other languages with a system font (Yu Gothic / Malgun Gothic / Microsoft YaHei on Windows) at 2x
## resolution so it stays sharp. Character names (REN, TORA) are never translated.

const PF = preload("res://scripts/pixel_font.gd")
const SAVE_PATH := "user://settings.cfg"

const LANG_NAMES := ["ENGLISH", "日本語", "한국어", "中文"]
const FONT_NAMES := [
	[],
	["Yu Gothic UI", "Yu Gothic", "Meiryo", "MS Gothic", "Noto Sans CJK JP", "sans-serif"],
	["Malgun Gothic", "Gulim", "Noto Sans CJK KR", "sans-serif"],
	["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"],
]

## English key -> [Japanese, Korean, Chinese]
const T := {
	# title
	"BATTLE": ["対戦", "대전", "对战"],
	"OFFLINE": ["オフライン対戦", "오프라인 대전", "离线对战"],
	"COMBO DOJO": ["コンボ道場", "콤보 도장", "连段道场"],
	"COMING SOON": ["今後実装予定", "추후 구현 예정", "敬请期待"],
	"W/S: SELECT    J OR ENTER: START    ESC: BACK": ["W/S: 選択    J / ENTER: 決定    ESC: 戻る",
		"W/S: 선택    J / ENTER: 결정    ESC: 뒤로", "W/S: 选择    J / ENTER: 确定    ESC: 返回"],
	"VS CPU": ["CPU対戦", "CPU 대전", "人机对战"],
	"VS 2P": ["2P対戦", "2P 대전", "双人对战"],
	"TRAINING": ["トレーニング", "트레이닝", "训练模式"],
	"CPU VS CPU": ["CPU観戦", "CPU 관전", "电脑对战"],
	"OPTIONS": ["オプション", "옵션", "设置"],
	"- PIXEL FIGHTING ACTION -": ["- シグルーンファイト　ピクセル格闘アクション -", "- 픽셀 격투 액션 -", "- 像素格斗动作 -"],
	"W/S: SELECT    J OR ENTER: START": ["W/S: 選択    J / ENTER: 決定", "W/S: 선택    J / ENTER: 결정", "W/S: 选择    J / ENTER: 确定"],
	"ENTER / × BUTTON: START    ALT+F4: QUIT": ["ENTER / × ボタン: 進む    ALT+F4: ゲームを終了", "ENTER / × 버튼: 시작    ALT+F4: 게임 종료", "ENTER / × 键: 开始    ALT+F4: 退出游戏"],
	"DEMO - PRESS ENTER": ["デモ - ENTERで戻る", "데모 - ENTER로 돌아가기", "演示 - 按ENTER返回"],
	# options
	"LANGUAGE": ["言語", "언어", "语言"],
	"BACK": ["戻る", "뒤로", "返回"],
	"CPU LEVEL": ["CPUの強さ", "CPU 난이도", "电脑难度"],
	"ROUNDS": ["ラウンド数", "라운드 수", "回合数"],
	"%d TO WIN": ["%d本先取", "%d판 선승", "%d局先胜"],
	"TIME LIMIT": ["制限時間", "제한 시간", "时间限制"],
	"NONE": ["なし", "없음", "无"],
	"BGM VOLUME": ["BGM音量", "BGM 음량", "音乐音量"],
	"SE VOLUME": ["効果音量", "효과음 음량", "音效音量"],
	"GRAPHICS": ["キャラの絵", "캐릭터 그림", "角色画面"],
	"PIXEL ART": ["ドット絵（試作）", "도트 그래픽(시험판)", "像素画（试作）"],
	"CLASSIC": ["これまでの絵", "기존 그림", "原来的画面"],
	"FULLSCREEN": ["フルスクリーン", "전체 화면", "全屏"],
	"KEY CONFIG": ["キー設定", "키 설정", "按键设置"],
	"KEYBOARD": ["キーボード", "키보드", "键盘"],
	"CONTROLLER": ["コントローラー", "컨트롤러", "手柄"],
	"PLAYER": ["プレイヤー", "플레이어", "玩家"],
	"AUTO": ["自動", "자동", "自动"],
	"PAD %d": ["パッド %d", "패드 %d", "手柄 %d"],
	"UP": ["上", "위", "上"],
	"DOWN": ["下", "아래", "下"],
	"LEFT": ["左", "왼쪽", "左"],
	"RIGHT": ["右", "오른쪽", "右"],
	"LIGHT PUNCH": ["弱パンチ", "약펀치", "轻拳"],
	"MEDIUM PUNCH": ["中パンチ", "중펀치", "中拳"],
	"HEAVY PUNCH": ["強パンチ", "강펀치", "重拳"],
	"LIGHT KICK": ["弱キック", "약킥", "轻脚"],
	"MEDIUM KICK": ["中キック", "중킥", "中脚"],
	"HEAVY KICK": ["強キック", "강킥", "重脚"],
	"D-PAD / STICK": ["十字キー / スティック", "방향 패드 / 스틱", "十字键 / 摇杆"],
	"PRESS A KEY": ["キーを押す", "키를 누르세요", "请按键"],
	"OR A BUTTON": ["またはボタン", "또는 버튼", "或按手柄键"],
	"RESET TO DEFAULT": ["初期設定に戻す", "기본값으로", "恢复默认"],
	"ESC: CANCEL": ["ESC: キャンセル", "ESC: 취소", "ESC: 取消"],
	"W/S: SELECT   A/D: CHANGE   ENTER: SET   ESC: BACK": ["W/S: 選択   A/D: 変更   ENTER: 設定   ESC: 戻る",
		"W/S: 선택   A/D: 변경   ENTER: 설정   ESC: 뒤로", "W/S: 选择   A/D: 更改   ENTER: 设置   ESC: 返回"],
	"SPECIFIC MOVE": ["特定の技", "특정 기술", "指定招式"],
	"REVERSAL MOVE": ["リバーサルの技", "리버설 기술", "起身反击招式"],
	"ST.LP": ["立ち弱P", "서서 약P", "站立轻拳"],
	"ST.MP": ["立ち中P", "서서 중P", "站立中拳"],
	"ST.HP": ["立ち強P", "서서 강P", "站立重拳"],
	"ST.LK": ["立ち弱K", "서서 약K", "站立轻脚"],
	"ST.MK": ["立ち中K", "서서 중K", "站立中脚"],
	"ST.HK": ["立ち強K", "서서 강K", "站立重脚"],
	"CR.LP": ["しゃがみ弱P", "앉아 약P", "下蹲轻拳"],
	"CR.MP": ["しゃがみ中P", "앉아 중P", "下蹲中拳"],
	"CR.HP": ["しゃがみ強P", "앉아 강P", "下蹲重拳"],
	"CR.LK": ["しゃがみ弱K", "앉아 약K", "下蹲轻脚"],
	"CR.MK": ["しゃがみ中K", "앉아 중K", "下蹲中脚"],
	"CR.HK": ["しゃがみ強K", "앉아 강K", "下蹲重脚"],
	"FIREBALL L": ["飛び道具（弱）", "장풍 (약)", "飞行道具（轻）"],
	"FIREBALL M": ["飛び道具（中）", "장풍 (중)", "飞行道具（中）"],
	"FIREBALL H": ["飛び道具（強）", "장풍 (강)", "飞行道具（重）"],
	"UPPER L": ["対空技（弱）", "대공기 (약)", "对空技（轻）"],
	"UPPER M": ["対空技（中）", "대공기 (중)", "对空技（中）"],
	"UPPER H": ["対空技（強）", "대공기 (강)", "对空技（重）"],
	"SUPER": ["超必殺技", "초필살기", "超必杀技"],
	" (L)": ["（弱）", " (약)", "（轻）"],
	" (M)": ["（中）", " (중)", "（中）"],
	" (H)": ["（強）", " (강)", "（重）"],
	"START POSITION": ["開始位置", "시작 위치", "初始位置"],
	"CENTER": ["中央", "중앙", "中央"],
	"DUMMY CORNER R": ["ダミーが右端", "더미가 오른쪽 구석", "陪练在右角"],
	"DUMMY CORNER L": ["ダミーが左端", "더미가 왼쪽 구석", "陪练在左角"],
	"PLAYER CORNER L": ["自分が左端", "내가 왼쪽 구석", "自己在左角"],
	"PLAYER CORNER R": ["自分が右端", "내가 오른쪽 구석", "自己在右角"],
	"A/D: CHOOSE   J: OK   S: CPU LEVEL / KEYS   ESC: BACK": ["A/D: 選択   J: 決定   S: CPUの強さ / キー設定   ESC: 戻る",
		"A/D: 선택   J: 결정   S: CPU 난이도 / 키 설정   ESC: 뒤로", "A/D: 选择   J: 确定   S: 电脑难度 / 按键设置   ESC: 返回"],
	"A/D: CPU LEVEL   W: BACK TO FIGHTERS   S: KEYS": ["A/D: CPUの強さ   W: キャラ選択へ   S: キー設定",
		"A/D: CPU 난이도   W: 캐릭터 선택으로   S: 키 설정", "A/D: 电脑难度   W: 返回角色选择   S: 按键设置"],
	"J: OPEN KEY CONFIG   W: BACK": ["J: キー設定を開く   W: 戻る", "J: 키 설정 열기   W: 뒤로", "J: 打开按键设置   W: 返回"],
	"KEY CONFIG (F3)": ["キー設定 (F3)", "키 설정 (F3)", "按键设置 (F3)"],
	"W/S: SELECT   A/D: CHANGE   ESC: BACK": ["W/S: 選択   A/D: 変更   ESC: 戻る", "W/S: 선택   A/D: 변경   ESC: 뒤로",
		"W/S: 选择   A/D: 更改   ESC: 返回"],
	# select
	"SELECT YOUR FIGHTER": ["キャラクターを選択", "캐릭터 선택", "选择角色"],
	"SELECT THE DUMMY": ["ダミーを選択", "더미 선택", "选择陪练"],
	"TRAINING: SELECT YOUR FIGHTER": ["トレーニング: キャラクターを選択", "트레이닝: 캐릭터 선택", "训练: 选择角色"],
	"STYLE: %s": ["タイプ: %s", "타입: %s", "类型: %s"],
	"SPEED": ["スピード", "스피드", "速度"],
	"POWER": ["パワー", "파워", "力量"],
	"WIND WAVE": ["風波拳", "풍파권", "风波拳"],
	"SKY FIST": ["天空拳", "천공권", "天空拳"],
	"STORM BLAST": ["嵐撃波", "폭풍격파", "岚击波"],
	"TIGER FLARE": ["虎炎弾", "호염탄", "虎炎弹"],
	"TIGER RISE": ["虎昇拳", "호승권", "虎升拳"],
	"TIGER CANNON": ["虎砲撃", "호포격", "虎炮击"],
	"HEAVEN FIST": ["天翔拳", "천상권", "天翔拳"],
	"TIGER FANG": ["虎牙拳", "호아권", "虎牙拳"],
	"RUSH": ["ラッシュ", "러시", "突进"],
	"TIDE RUSH": ["潮流突", "조류돌격", "潮流突"],
	"REEF GLIDE": ["珊瑚滑り", "산호 활주", "珊瑚滑行"],
	"SKY BREACH": ["海跳頭突", "해약 박치기", "海跃头槌"],
	"TAIL WHEEL": ["尾輪落とし", "꼬리 회전 내려찍기", "尾轮落"],
	"DEEP GULP": ["深海呑み", "심해 삼키기", "深海吞噬"],
	"STAR TIDE": ["千星潮", "천성조", "千星潮"],
	"SUPER LV1": ["超必殺技（Lv1）", "초필살기 (Lv1)", "超必杀技（Lv1）"],
	"DUMMY": ["ダミー", "더미", "陪练"],
	"COLOR": ["カラー", "컬러", "颜色"],
	"BUTTONS": ["ボタン", "버튼", "按键"],
	"OK": ["決定", "결정", "确定"],
	"BUTTON SETTINGS": ["ボタン設定を変える", "버튼 설정 변경", "更改按键设置"],
	# stage select
	"SELECT THE STAGE": ["ステージ選択", "스테이지 선택", "选择场地"],
	"SUNSET TEMPLE": ["夕焼けの山寺", "노을 진 산사", "夕照山寺"],
	"FROZEN FJORD": ["氷の入り江", "얼음의 피오르", "冰封峡湾"],
	"NEON ROOFTOP": ["ネオン街の屋上", "네온가 옥상", "霓虹天台"],
	"STAGE: %s": ["ステージ：%s", "스테이지: %s", "场地：%s"],
	"A/D: CHOOSE   J: OK   ESC: BACK": ["A/D: 選択   J: 決定   ESC: 戻る", "A/D: 선택   J: 결정   ESC: 뒤로", "A/D: 选择   J: 确定   ESC: 返回"],
	"A/D: STAGE   J: READY   ESC: BACK": ["A/D: ステージ   J: 決定   ESC: 戻る", "A/D: 스테이지   J: 결정   ESC: 뒤로", "A/D: 场地   J: 确定   ESC: 返回"],
	"A/D: COLOR   J: OK   ESC: BACK": ["A/D: カラー   J: 決定   ESC: 戻る", "A/D: 컬러   J: 결정   ESC: 뒤로", "A/D: 颜色   J: 确定   ESC: 返回"],
	"W/S: CHOOSE   J: OK   ESC: BACK": ["W/S: 選択   J: 決定   ESC: 戻る", "W/S: 선택   J: 결정   ESC: 뒤로", "W/S: 选择   J: 确定   ESC: 返回"],
	"A/D: CHOOSE   J: OK   ESC: BACK   F3: KEYS": ["A/D: 選択   J: 決定   ESC: 戻る   F3: キー設定",
		"A/D: 선택   J: 결정   ESC: 뒤로   F3: 키 설정", "A/D: 选择   J: 确定   ESC: 返回   F3: 按键设置"],
	"P1: A/D + J     P2: ARROWS + NUM1     ESC: BACK   F3: KEYS": ["P1: A/D + J     P2: 矢印キー + テンキー1     ESC: 戻る   F3: キー設定",
		"P1: A/D + J     P2: 방향키 + 숫자패드1     ESC: 뒤로   F3: 키 설정", "P1: A/D + J     P2: 方向键 + 小键盘1     ESC: 返回   F3: 按键设置"],
	# fight
	"ROUND %d": ["ラウンド %d", "라운드 %d", "第 %d 回合"],
	"FIGHT!": ["ファイト！", "파이트!", "开始！"],
	"TIME UP": ["タイムアップ", "타임 업", "时间到"],
	"%s WINS": ["%s の勝ち", "%s 승리", "%s 获胜"],
	"DRAW": ["引き分け", "무승부", "平局"],
	"THROW TECH": ["投げ抜け", "잡기 풀기", "拆投"],
	"HIT COMBO": ["ヒット", "히트", "连击"],
	"COUNTER": ["カウンター", "카운터", "反击"],
	"SPECIAL COUNTER": ["スペシャルカウンター", "스페셜 카운터", "特殊反击"],
	"ROLL CATCH": ["ロールキャッチ", "롤 캐치", "翻滚捕捉"],
	"DRAW GAME": ["引き分け", "무승부", "平局"],
	"%s WINS!": ["%s の勝利！", "%s 승리!", "%s 获胜！"],
	"%s IS THE CHAMPION": ["%s がチャンピオン", "%s 챔피언", "%s 是冠军"],
	"CREATE ROOM": ["部屋を作る", "방 만들기", "创建房间"],
	"ENTER ROOM CODE": ["ルームコードで入る", "룸 코드로 입장", "用房间代码加入"],
	"PLAY A FRIEND WITH A ROOM CODE": ["ルームコードを友達に伝えて対戦します", "룸 코드를 친구에게 알려 대전합니다", "把房间代码告诉朋友进行对战"],
	"PREPARING THE ROOM...": ["部屋を準備しています...", "방을 준비하는 중...", "正在准备房间..."],
	"TYPE THE ROOM CODE": ["ルームコードを入力してください", "룸 코드를 입력하세요", "请输入房间代码"],
	"THIS CODE ONLY WORKS ON THE SAME NETWORK": ["このコードは同じネットワーク（同じ Wi-Fi など）の中だけで使えます", "이 코드는 같은 네트워크(같은 Wi-Fi 등)에서만 사용할 수 있습니다", "此代码只能在同一网络（同一 Wi-Fi 等）内使用"],
	"FOR A FRIEND FAR AWAY, LET THEM CREATE THE ROOM": ["離れた友達と遊ぶときは、相手に部屋を作ってもらってください", "멀리 있는 친구와 할 때는 상대가 방을 만들게 하세요", "与远处的朋友对战时，请让对方创建房间"],
	"C: COPY    R: TRY AGAIN    ESC: BACK": ["C: コードをコピー    R: もう一度    ESC: 戻る", "C: 코드 복사    R: 다시 시도    ESC: 뒤로", "C: 复制代码    R: 重试    ESC: 返回"],
	"ONLINE": ["オンライン対戦", "온라인 대전", "联机对战"],
	"ROOM CODE": ["ルームコード", "룸 코드", "房间代码"],
	"SEND THIS CODE TO YOUR OPPONENT": ["このコードを相手に伝えてください", "이 코드를 상대에게 알려 주세요", "请把这个代码告诉对手"],
	"C: COPY THE CODE    ESC: BACK": ["C: コードをコピー    ESC: 戻る", "C: 코드 복사    ESC: 뒤로", "C: 复制代码    ESC: 返回"],
	"THE CODE WAS COPIED": ["コードをコピーしました", "코드를 복사했습니다", "代码已复制"],
	"NO UPNP ROUTER FOUND": ["UPnP に対応したルーターが見つかりません", "UPnP 공유기를 찾지 못했습니다", "没有找到支持 UPnP 的路由器"],
	"THE ROUTER REFUSED TO OPEN THE PORT": ["ルーターがポートの開放を断りました", "공유기가 포트 열기를 거부했습니다", "路由器拒绝打开端口"],
	"COULD NOT GET THE INTERNET ADDRESS": ["インターネット側のアドレスを取得できません", "인터넷 주소를 가져오지 못했습니다", "无法获取互联网地址"],
	"THE ROUTER IS BEHIND ANOTHER ROUTER (SHARED ADDRESS)": ["ルーターの外にさらに別のルーターがあります（共有アドレス）", "공유기 바깥에 다른 공유기가 있습니다 (공유 주소)", "路由器外面还有另一层路由器（共享地址）"],
	"CONNECTING...": ["接続しています...", "연결 중...", "正在连接..."],
	"CTRL+V: PASTE    ENTER: CONNECT    ESC: BACK": ["CTRL+V: 貼り付け    ENTER: 接続    ESC: 戻る", "CTRL+V: 붙여넣기    ENTER: 연결    ESC: 뒤로", "CTRL+V: 粘贴    ENTER: 连接    ESC: 返回"],
	"THAT IS NOT A ROOM CODE": ["ルームコードが正しくありません", "올바른 룸 코드가 아닙니다", "房间代码不正确"],
	"NO ANSWER YET - CHECK THE CODE": ["まだ応答がありません。コードを確かめてください", "아직 응답이 없습니다. 코드를 확인하세요", "还没有回应，请检查代码"],
	"WAITING FOR A PLAYER...": ["相手を待っています...", "상대를 기다리는 중...", "等待对手..."],
	"ESC: BACK": ["ESC: 戻る", "ESC: 뒤로", "ESC: 返回"],
	"COULD NOT OPEN THE PORT": ["ポートを開けませんでした（もう1つ起動していませんか？）", "포트를 열 수 없습니다", "无法打开端口"],
	"CONNECTION LOST": ["接続が切れました", "연결이 끊겼습니다", "连接已断开"],
	"THE OPPONENT LEFT": ["相手が抜けました", "상대가 나갔습니다", "对手已离开"],
	"YOU": ["あなた", "나", "你"],
	"OPPONENT": ["相手", "상대", "对手"],
	"READY": ["準備OK", "준비 완료", "准备完毕"],
	"SELECTING": ["選択中", "선택 중", "选择中"],
	"A/D: CHARACTER   W/S: COLOR   J: READY   ESC: BACK": ["A/D: キャラ   W/S: 色   J: 決定   ESC: 戻る",
		"A/D: 캐릭터   W/S: 색   J: 결정   ESC: 뒤로", "A/D: 角色   W/S: 颜色   J: 确定   ESC: 返回"],
	"PING %d MS": ["通信 %d ミリ秒", "핑 %d ms", "延迟 %d 毫秒"],
	"WAITING FOR THE OPPONENT...": ["相手を待っています...", "상대를 기다리는 중...", "等待对手..."],
	"PRESS ESC AGAIN TO LEAVE": ["もう一度 ESC で対戦をやめます", "ESC를 한 번 더 누르면 나갑니다", "再按一次 ESC 退出"],
	"LEAVE": ["やめる", "나가기", "离开"],
	"OPPONENT: %s": ["相手: %s", "상대: %s", "对手: %s"],
	"REPLAY": ["リプレイ", "리플레이", "回放"],
	"NO REPLAYS YET": ["リプレイはまだありません", "리플레이가 아직 없습니다", "还没有回放"],
	"W/S: SELECT    J OR ENTER: PLAY    ESC: BACK": ["W/S: 選択    J / ENTER: 再生    ESC: 戻る",
		"W/S: 선택    J / ENTER: 재생    ESC: 뒤로", "W/S: 选择    J / ENTER: 播放    ESC: 返回"],
	"ENTER: PAUSE    HOLD RIGHT: FAST    ESC: END": ["ENTER: 一時停止    右を押し続ける: 早送り    ESC: 終了",
		"ENTER: 일시정지    오른쪽 길게: 빨리 감기    ESC: 종료", "ENTER: 暂停    按住右: 快进    ESC: 结束"],
	"REMATCH": ["再戦", "재대전", "再战"],
	"CHARACTER SELECT": ["キャラクター選択", "캐릭터 선택", "角色选择"],
	"TITLE": ["タイトルへ", "타이틀로", "返回标题"],
	"PRESS ENTER": ["ENTERを押してください", "ENTER를 누르세요", "请按 ENTER"],
	"PAUSE": ["ポーズ", "일시정지", "暂停"],
	"ESC: RESUME    BACKSPACE: TITLE    F3: KEY CONFIG": ["ESC: 再開    BACKSPACE: タイトルへ    F3: キー設定",
		"ESC: 계속    BACKSPACE: 타이틀로    F3: 키 설정", "ESC: 继续    BACKSPACE: 返回标题    F3: 按键设置"],
	# training menu
	"TRAINING SETTINGS": ["トレーニング設定", "트레이닝 설정", "训练设置"],
	"DUMMY SETTINGS": ["ダミー設定", "더미 설정", "陪练设置"],
	"DISPLAY SETTINGS": ["表示設定", "표시 설정", "显示设置"],
	"HP / GAUGE / POSITION": ["体力・ゲージ・位置", "체력 / 게이지 / 위치", "体力・能量・位置"],
	"RECORD / PLAYBACK": ["録画・再生", "녹화 / 재생", "录制・播放"],
	"W/S: SELECT   J: OK   ESC: CLOSE": ["W/S: 選択   J: 決定   ESC: 閉じる", "W/S: 선택   J: 결정   ESC: 닫기", "W/S: 选择   J: 确定   ESC: 关闭"],
	"W/S: SELECT   A/D: CHANGE   J: OK   ESC: BACK": ["W/S: 選択   A/D: 変更   J: 決定   ESC: 戻る", "W/S: 선택   A/D: 변경   J: 결정   ESC: 뒤로", "W/S: 选择   A/D: 更改   J: 确定   ESC: 返回"],
	"DUMMY ACTION": ["ダミーの状態", "더미 동작", "陪练动作"],
	"COMMAND LIST": ["コマンド表", "커맨드 리스트", "出招表"],
	"STAND": ["立ち", "서기", "站立"],
	"CROUCH": ["しゃがみ", "앉기", "下蹲"],
	"JUMP": ["ジャンプ", "점프", "跳跃"],
	"DUMMY GUARD": ["ダミーのガード", "더미 가드", "陪练防御"],
	"OFF": ["オフ", "끄기", "关"],
	"ON": ["オン", "켜기", "开"],
	"GUARD ALL": ["すべてガード", "전부 가드", "全部防御"],
	"JUST GUARD ALL": ["すべてジャストガード", "전부 저스트 가드", "全部精准防御"],
	"GUARD FROM 2ND HIT": ["2発目からすべてガード", "2타째부터 전부 가드", "第2击起全部防御"],
	"DUMMY THROW TECH": ["ダミーの投げ抜け", "더미 잡기 풀기", "陪练拆投"],
	"DUMMY WAKEUP": ["ダミーの起き上がり", "더미 기상", "陪练起身"],
	"NORMAL": ["通常", "일반", "普通"],
	"QUICK RISE": ["その場受け身", "제자리 낙법", "原地受身"],
	"BACK RISE": ["後ろ受け身", "후방 낙법", "后方受身"],
	"FORWARD RISE": ["前受け身", "전방 낙법", "前方受身"],
	"RANDOM": ["ランダム", "랜덤", "随机"],
	"COUNTER HIT": ["カウンターヒット", "카운터 히트", "反击判定"],
	"HP RECOVERY": ["体力回復", "체력 회복", "体力恢复"],
	"POWER GAUGE": ["パワーゲージ", "파워 게이지", "能量槽"],
	"AUTO REFILL": ["自動回復", "자동 회복", "自动恢复"],
	"ALWAYS MAX": ["常にMAX", "항상 MAX", "始终全满"],
	"DAMAGE INFO": ["ダメージ表示", "대미지 표시", "伤害信息"],
	"TOP CENTER": ["上中央", "상단 중앙", "上方中间"],
	"TOP LEFT": ["左上", "좌측 상단", "左上"],
	"TOP RIGHT": ["右上", "우측 상단", "右上"],
	"INPUT HISTORY": ["入力履歴", "입력 기록", "输入记录"],
	"FRAME METER": ["フレームメーター", "프레임 미터", "帧数表"],
	"HITBOXES": ["当たり判定表示", "판정 표시", "判定框显示"],
	"PLAYBACK": ["再生方法", "재생 방식", "播放方式"],
	"ONCE": ["1回", "1회", "一次"],
	"LOOP": ["ループ", "반복", "循环"],
	"RECORD DUMMY (F1)": ["ダミー録画 (F1)", "더미 녹화 (F1)", "录制陪练 (F1)"],
	"PLAY RECORDING (F2)": ["録画を再生 (F2)", "녹화 재생 (F2)", "播放录像 (F2)"],
	"RESET POSITION": ["位置リセット", "위치 리셋", "重置位置"],
	"RESUME": ["再開", "계속", "继续"],
	"EXIT TO TITLE": ["タイトルへ戻る", "타이틀로", "返回标题"],
	# training HUD
	"ESC: SETTINGS   R: RESET   F1: REC   F2: PLAY   F3: KEYS": ["ESC: 設定   R: リセット   F1: 録画   F2: 再生   F3: キー設定",
		"ESC: 설정   R: 리셋   F1: 녹화   F2: 재생   F3: 키 설정", "ESC: 设置   R: 重置   F1: 录制   F2: 播放   F3: 按键设置"],
	"RECORD READY - YOU CONTROL THE DUMMY - F1: START": ["録画準備 - ダミーを操作中 - F1: 録画開始",
		"녹화 준비 - 더미 조작 중 - F1: 녹화 시작", "录制准备 - 正在操作陪练 - F1: 开始录制"],
	"REC  %.1f / %.1f   F1: STOP": ["録画中  %.1f / %.1f   F1: 停止", "녹화 중  %.1f / %.1f   F1: 정지",
		"录制中  %.1f / %.1f   F1: 停止"],
	"PLAY  %.1f / %.1f%s   F2: STOP": ["再生中  %.1f / %.1f%s   F2: 停止", "재생 중  %.1f / %.1f%s   F2: 정지",
		"播放中  %.1f / %.1f%s   F2: 停止"],
	"RECORD READY": ["録画準備", "녹화 준비", "录制准备"],
	"RECORDING": ["録画開始", "녹화 시작", "开始录制"],
	"RECORDED": ["録画完了", "녹화 완료", "录制完成"],
	"NO RECORDING": ["録画がありません", "녹화 없음", "没有录像"],
	"PLAY START": ["再生開始", "재생 시작", "开始播放"],
	"PLAYBACK STOP": ["再生停止", "재생 정지", "停止播放"],
	"DAMAGE": ["ダメージ", "대미지", "伤害"],
	"COMBO DAMAGE": ["コンボダメージ", "콤보 대미지", "连击伤害"],
	"MAX COMBO": ["最大コンボ", "최대 콤보", "最高连击"],
	"HITS": ["ヒット数", "히트 수", "击中数"],
	"RESET STRIKE": ["リセットストライク", "리셋 스트라이크", "重置冲击"],
	"ATTACK LEVEL": ["攻撃属性", "공격 속성", "攻击属性"],
	"HIGH": ["上段", "상단", "上段"],
	"OVERHEAD": ["中段", "중단", "中段"],
	"LOW": ["下段", "하단", "下段"],
	"THROW": ["投げ", "잡기", "投技"],
	"SCALING": ["補正", "보정", "补正"],
	"STARTUP %s  TOTAL %dF  ADV %s": ["発生 %s  全体 %dF  有利 %s", "발생 %s  전체 %dF  이득 %s", "发生 %s  全体 %dF  有利 %s"],
	"START": ["発生", "발생", "发生"],
	"ACTIVE": ["持続", "지속", "持续"],
	"RECOV": ["硬直", "경직", "硬直"],
	"STUN": ["のけぞり", "피격", "受击"],
}

static var lang := 0
static var _fonts := {}


static func t(s: String) -> String:
	if lang == 0 or not T.has(s):
		return s
	return T[s][lang - 1]


static func set_lang(i: int) -> void:
	lang = clampi(i, 0, LANG_NAMES.size() - 1)


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		set_lang(int(cf.get_value("general", "language", 0)))


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("general", "language", lang)
	cf.save(SAVE_PATH)


static func _ascii(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) > 127:
			return false
	return true


## Font for the current language (language names on the options screen use every language's font).
static func _font() -> Font:
	var key := maxi(lang, 1)
	if not _fonts.has(key):
		var f := SystemFont.new()
		var names := PackedStringArray(FONT_NAMES[key])
		for i in range(1, FONT_NAMES.size()):
			if i != key:
				names.append_array(PackedStringArray(FONT_NAMES[i]))
		f.font_names = names
		f.font_weight = 700
		f.allow_system_fallback = true
		_fonts[key] = f
	return _fonts[key]


static func text_width(text: String, scale: int = 1) -> float:
	if _ascii(text):
		return float(PF.text_width(text, scale))
	var fs := 14 * scale
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0


static func draw_text(ci: CanvasItem, pos: Vector2, text: String, scale: int = 1, color: Color = Color.WHITE,
		outline: Color = Color(0, 0, 0, 0), rows: Array = []) -> void:
	if _ascii(text):
		PF.draw_text(ci, pos, text, scale, color, outline, rows)
		return
	var f := _font()
	var fs := 14 * scale   # the pixel font is 7 units tall per scale step; drawn at half scale = 2x resolution
	var base := roundf((fs + f.get_ascent(fs) - f.get_descent(fs)) / 2.0)
	var col: Color = rows[3] if rows.size() == 7 else color
	ci.draw_set_transform(pos.round(), 0.0, Vector2(0.5, 0.5))
	if outline.a > 0.0:
		ci.draw_string_outline(f, Vector2(0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, 3 * scale), outline)
	ci.draw_string(f, Vector2(0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_centered(ci: CanvasItem, cx: float, y: float, text: String, scale: int = 1,
		color: Color = Color.WHITE, outline: Color = Color(0, 0, 0, 0), rows: Array = []) -> void:
	draw_text(ci, Vector2(roundf(cx - text_width(text, scale) / 2.0), y), text, scale, color, outline, rows)


# ------------------------------------------------------------------ zoom of the selected menu item

const ZOOM := 1.25     # size of the selected item's text
const ZOOM_T := 9.0    # frames to grow, and to shrink back
static var _zooms := {}   # item key -> [progress 0-1, frame of the last draw]


## Text size of a menu item: glides up to ZOOM while it is selected and back to 1 when it is not. Call it once per
## item and drawn frame. `key` must be different for every item; an item that was not on screen starts at size 1.
static func zoom(key: String, on: bool, frame: int) -> float:
	var s: Array = _zooms.get(key, [0.0, -99])
	var dt: int = frame - int(s[1])
	if dt < 0 or dt > 6:
		s = [0.0, frame]
		dt = 1
	var v := move_toward(float(s[0]), 1.0 if on else 0.0, dt / ZOOM_T)
	_zooms[key] = [v, frame]
	return lerpf(1.0, ZOOM, smoothstep(0.0, 1.0, v))


## The zoom `z`, held back so that `w` units of text (at size 1) stay inside `room`.
static func fit(z: float, w: float, room: float) -> float:
	return clampf(room / maxf(w, 1.0), 1.0, z)


## draw_text at zoom `z`. anchor = the point that stays in place: 0 left end, 0.5 middle, 1 right end.
## `pos` is the top left corner the text has at size 1.
static func draw_zoomed(ci: CanvasItem, pos: Vector2, text: String, scale: int, color: Color, outline: Color,
		z: float, anchor: float = 0.0) -> void:
	if z <= 1.001:
		draw_text(ci, pos, text, scale, color, outline)
		return
	var off := Vector2(roundf(text_width(text, scale) * anchor), 3.0 * scale)
	pos = pos.round() + off
	if _ascii(text):
		ci.draw_set_transform(pos, 0.0, Vector2(z, z))
		PF.draw_text(ci, -off, text, scale, color, outline)
	else:
		# letters made for the full size, so the settled text is sharp
		var f := _font()
		var fs := roundi(14 * scale * ZOOM)
		var base := roundf((fs + f.get_ascent(fs) - f.get_descent(fs)) / 2.0)
		var at := Vector2(-f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * anchor, base - 6.0 * scale * ZOOM).round()
		var k := 0.5 * z / ZOOM
		ci.draw_set_transform(pos, 0.0, Vector2(k, k))
		ci.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, 3 * scale), outline)
		ci.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_zoomed_centered(ci: CanvasItem, cx: float, y: float, text: String, scale: int, color: Color,
		outline: Color, z: float) -> void:
	draw_zoomed(ci, Vector2(roundf(cx - text_width(text, scale) / 2.0), y), text, scale, color, outline, z, 0.5)
