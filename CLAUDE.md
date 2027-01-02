# SIGRUN FIGHT — Claude 用プロジェクトメモ

このファイルは Claude がセッション開始時に読む引き継ぎメモです。
デスクトップPCとノートPCの両方で、Git（GitHub の非公開リポジトリ）を通して同じ内容を共有します。

## 概要
- ゲーム名: **SIGRUN FIGHT（シグルーンファイト）**。DOT FIST →（2026-12-24）SIGRUN BOUT →（2026-12-31）SIGRUN FIGHT と変更（どちらもユーザー決定。Sigrún＝北欧神話の戦乙女、sigr 勝利＋rún 秘密）。ロゴはどの言語でも英字、日本語では副題にカタカナ。
  保存先 `user://` はゲーム名で決まるので、初回起動時に config.gd `import_old_data()` が旧名のフォルダ（`OLD_NAMES`、新しい順に最初に見つかったもの）の設定とリプレイをコピーする（旧フォルダは残す。テスト `test_import`）。名前をまた変えたら `OLD_NAMES` の先頭に足す。作業フォルダ名と GitHub のリポジトリ名は変えていない
- 道着以外のいろいろなテイストのキャラも追加する予定（世界観を和風に限定しない）
- Godot **4.7.2** 製のオリジナル2D対戦格闘ゲーム（夕焼けの山寺ステージ）。両方のPCで同じバージョンを使うこと
- 音声ファイルは使っていない。背景・効果音・BGM はコードで生成。キャラはドット絵（`art/*.dat`、試作）か、従来のコード描画（OPTIONS の GRAPHICS で切り替え）
- キャラ: REN（青い道着・スピード型）、TORA（黒髪に白い毛束・黒い上着と緑のズボン・パワー型）、PAMUO（ジンベエザメの獣人・ラッシュ型。2027-01-01 追加）。同キャラ対戦時は2P側が色違い
- モード: VS CPU / VS 2P / TRAINING / CPU VS CPU（デモ）
- 2ラウンド先取、99カウント
- ユーザーは日本語で会話する。説明やメモは日本語で書く

## ファイル構成
- `project.godot` 設定（ビューポート 960x540、60fps、GL Compatibility）
- `main.tscn` メインシーン（main.gd を持つ Node2D）
- `scripts/main.gd` 進行・入力・当たり判定・カメラ・HUD・メニュー
- `scripts/fighter.gd` 状態遷移、技データ `MOVES`、キャラ描画
- `scripts/poses.gd` ポーズ（11関節の座標）
- `scripts/pamuo.gd` PAMUO の専用技データ、`scripts/poses_pamuo.gd` 専用ポーズ（`tools/sprites/pamuo.py` が書き出すので手で直さない）
- `scripts/sprites.gd` ドット絵の読み込み・コマ選び・色替え・表示。`art/<キャラ>.dat` がゲーム用データ
- `tools/sprites/` ドット絵を作る道具（Python、numpy と Pillow。`.gdignore` でゲームには含まれない）。`sheets/*.png` が手直しできるシート
- `scripts/ai.gd` CPU の思考
- `scripts/training.gd` トレーニング（ダミー、HP回復、ダメージ表示、入力履歴、フレームメーター、当たり判定表示、設定メニュー）
- `scripts/stage.gd` 背景（空・山・五重塔・鳥居・観客・提灯・床）。静止部分は2倍解像度で事前生成
- `scripts/stage_layers.gd` 追加ステージの共通部品（stage.gd を継承）。`scripts/stage_fjord.gd` 氷の入り江、`scripts/stage_neon.gd` ネオン街の屋上
- `scripts/sfx.gd` 効果音と BGM の合成（山寺の曲）と再生
- `scripts/music.gd` 追加ステージの曲（氷の入り江・ネオン街の屋上）の作曲データと合成
- `scripts/replay.gd` リプレイの保存・読み込み（記録と再生の進行は main.gd）
- `scripts/snapshot.gd` オブジェクトの変数をまとめて保存・復元（巻き戻し用）
- `scripts/netplay.gd` オンライン対戦（ルームマッチ）の通信とロールバックの進行（UPnP・ルームコードも）
- `scripts/pixel_font.gd` 5x7 ドットフォント（英数字のみ。ゲーム内の文字は英語）
- `README.md` 遊び方（日本語）
- `docs/online_determinism.md` オンライン対応に向けた決定性の調査（2026-12-20。乱数の共有が最大の問題、直す順番）
- `dist/はじめにお読みください.txt` 友達に配る zip に同梱する説明書（UTF-8 BOM。操作・技・通信対戦の手順を変えたらこれも更新）
- `docs/netplay_test.md` 通信対戦を実機2台で試す手順（確かめる項目の表つき）
- `tests/` 自動テスト用の Godot スクリプト（`.gdignore` でゲームには含まれない）。使い方と一覧は `tests/README.md`

## 座標と描画のルール
- HUD・メニューは論理座標 480x270 で描く（`RS = 2.0` で 960x540 に拡大）
- バトル部分はワールド座標を `Z` 倍で描く。`Z` は2人の距離に応じて 1.2〜1.7 に変化
  （main.gd の `Z_MAX` / `Z_MIN` / `ZOOM_MARGIN`）
- 2人の最大距離 `MAX_SEP` = `W / Z_MIN - EDGE * 2`（=356）。最小ズームで2人がちょうど画面の左右端（中心が端から `EDGE`=22）に立つ距離。
  `_constrain(prev_x)` は、そのフレームに相手から離れる方向へ動いた側だけを押し戻す（相手は引きずらない）。
  `_update_camera` は補間後のカメラ位置も、2人が画面端の内側に収まるように補正する
- 毎フレームの描き直しは main の `_redraw_all()` を通す。最小化中は描き直さない（ドライバーが描画データをためこみ、メモリが毎秒約1GB増えた。2026-12-31 修正。試合は進む）
- ステージ幅 520（`STAGE_W`）、地面は y=0、上方向がマイナス。キャラの身長は約68
- ジャンプ時はカメラが上に追従（`cam_y`）し、背景は層ごとに視差スクロール
- キャラ描画の線の太さは `fighter.px`（画面1ドット分のワールド単位。ズームに合わせてカメラが設定）を基準にする
- ポーズは `draw_pose` で補間してなめらかに切り替える
- ドット絵（2026-12-31 ユーザー依頼「一回実装してみてほしい」の試作）: `Config.pixel_art`（OPTIONS の GRAPHICS、初期値オン）。**見た目だけで試合には影響しない**。1ドット = 1/1.5 ワールド単位、1キャラ198コマ。
  コマは `sprites.gd pick()` が `pose_name()` 行きのコマ（key / mid=中割り / loop=待機・歩き・しゃがみ・勝ち / roll）から `draw_pose` に一番近いものを選ぶ（状態を持たないので巻き戻しでも同じ絵）。
  絵は色番号（素材6×濃さ6）で持ち、`palette()` が9色のカラー・被弾の白・残像の色を作る。テクスチャは使うときに1コマずつ作る（約0.4ms）。シートのないキャラは従来の描画になる。
  **poses.gd のポーズや技を足した・変えたら `python tools/sprites/build.py` で作り直す**（約20秒。コマの一覧は frames.py、体の描き方とキャラの設定は figure.py）。
  REN の見た目（2026-12-31 ユーザーが Gemini で作った絵が手本）: 両腕とも肩先までまくれた破れ袖、鉢巻の垂れは後ろへ少し出て下へ、立ちの構えは総合格闘技風（前後に開いた足。手前の足＝右足は外＝画面の手前側へ開き、ひざとつま先が斜め手前を向く。frames.py の `OUT`、figure.py `leg(out=)`。後ろへ大きく引く形はユーザーの意図と違い不採用。背中は丸めず、腕は元の構えの形＝猫背と長く見える腕はユーザーが不採用。目は手本の絵の2ドットの高さの目。いずれも 2026-12-31 ユーザー依頼。frames.py の `LOOK` / `HEEL` で REN の絵だけ変えていて、poses.gd とコマ選びは元のまま）、両手首に赤い布、鉢巻は眉のすぐ上の低い位置、肩から斜めの赤い市松の紐、もみあげの編み髪と金の飾り、長い鉢巻。頭は `tools/sprites/heads/ren_<normal/hurt/shout>.png` を貼る（この PNG を直して build.py で全コマに反映。色は palette.py の REN の色だけ）。両腕は同じ太さ・同じ赤い布（こぶしと腕を見分けるため、2026-12-31 ユーザー依頼）。体は figure.py の `near_wrap` / `sash` / `stamp`。左向きは反転なので布を巻いた腕が入れ替わる。従来のコード描画（GRAPHICS を切り替えた側）は前のデザインのまま
  TORA の見た目（2026-12-31 ユーザーが Gemini で作った絵が手本。金髪とオレンジの服はやめた）: 白い毛束の黒髪、袖なしの黒い上着（帯の下のすそも黒）、緑のズボン、金の帯、腕の虎じま、両手首に茶色の革バンド。構え・右足の開き・かかと・前傾は REN と同じ（frames.py の `LOOK` / `HEEL` / `OUT` を2人で共用）。
  頭は `heads/tora_*.png`。figure.py の `vest`（上着の色の枠＝BAND）/ `shoulder_strap` / `stripes`。革バンドは帯の色（BELT）の影で塗るので、main.gd の `pals` では band＝上着、belt＝帯と革バンド。palette.py と `pals` の先頭は同じ色にする
  PNG を手で直したら `python tools/sprites/pack.py` で反映（build.py は手直しした PNG を上書きしない。`--force` で上書き）。exe には `include_filter="*.dat"` で入る。
  残る弱点: ズームが 1.2〜1.7 倍で連続に変わるので、ドットの大きさが場所により1画面ドットずれる。テスト `test_pixel` / `shot_pixel` / `shot_hit`
  動きの絵（2026-12-31 ユーザー依頼、2キャラ共通）: 立ちの構え・歩き・弱中パンチ・立ちガードは少し前傾（frames.py の `LEAN`＝腰→胸の角度。背中は丸めず腰から傾ける。当てる手の位置は変えない）。しゃがみは片ひざを床近くまで折った形（frames.py の `_squat`。太もも・すねの長さは立ちと同じ）。歩きは構えたまま両足が少し浮く軽い跳ね（足は交差しない）で、10コマ×3F＝1周30F。後ろ歩きは同じコマの逆順（`walk()`・`WALK_N`、`LOOP_STEP`。向きはレバーで見分ける。移動速度は別で、main.gd の "walk"）。
  浮いている脚は `full_legs()` が太ももとすねの長さを保って曲げる（けりの構え・ジャンプ・中割りで縮んで見えないように）。開いた手の指は figure.py `hand_()`（輪郭色の下地＋細い肌。玉は両手を上下に構える＝種類 `up` / `down`、2026-12-31 ユーザー依頼。指は付け根が影・指先が明るい3段階、`Part.bare` は輪郭をつけない印。玉の手は 0.8 倍）。
  攻撃の持続中は fighter.gd `shown_pose()` が伸びきった姿勢でコマを選ぶ（ヒットストップで止まる絵が伸びた絵になる。判定やフレームは変えていない）

- 必殺技の整備（2027-01-02 ユーザー依頼）: **全キャラの必殺技を3つずつ**にする。REN から1つずつ、性能・コマンド・モーションを細かく相談して決めてから作る（TORA は今2つ、PAMUO は今4つなので1つ減らす）。
  決まったもの: REN の玉 236P＝コマンドと性能は今のまま（ユーザー決定）、片手を後ろへ引き、下から前へ振り抜くモーション、渦を巻く風の玉。超必殺の玉と撃ち方、TORA の玉は変えていない
  REN の対空技 623P（2027-01-03）＝コマンド・性能・突き上げの形は今のまま（ユーザー決定）、足元から手の先へ体に巻きつくらせんの風を足した（`"rise": "wind"`、main `_draw_rise_wind`。`move_t` だけから描き、奥の半周はキャラの後ろ、手前の半周は前に描く。Lv1 超必殺 upper_s には付けていない）。テスト `shot_rise`
  上昇中に、らせんと同じ向き・同じ速さで体も1回転する（2027-01-03 ユーザー依頼。45度ずつ8方向×2F＝16F、`RISE_TURN`。ポーズ rise1〜7）。絵は figure.py `draw_spin`（関節に奥行き `SPIN_Z` を持たせて縦の軸で回す。背中・正面の頭は `heads/ren_back / back34 / front.png`）で、コマの指定は frames.py の `SPIN`。up2 を変えたら poses_ren.gd の rise の座標も `spin_joints` で計算し直す。風の音は sfx `_gale`（"risewind"、弱ほど高く強ほど低い）
  REN だけの見た目は `chars[0]` の `"poses": "ren"`（`scripts/poses_ren.gd`。"idle" のない表は共通のポーズに足すだけ）、`"anims"`（技名 → `anim` と同じ形の列。見た目だけで、技データより先に見る。fighter.gd `_anim()`）、`"ball": "wind"`（main `_draw_wind_ball`、振り抜いた跡は effect "gust"。玉の後ろは玉の軸に巻きつくらせん＝`_draw_wind_blade`。波線の尾はユーザーが不採用、2027-01-02。巻きの間隔を広げると波線に見えるので詰めておく。発生の瞬間だけ低い風の音 "ballwind"（共通の発射音 "fireball" と必殺技の成立音 "special" は高くて合わないとユーザーが不採用。REN の通常の玉では鳴らさない。TORA の玉と超必殺は "fireball" のまま）＝対空技の高い風の音 "risewind" と差をつける、2027-01-03 ユーザー依頼）。絵の設定は frames.py の `OWN` / `OWN_TRANS` / `_WIND`
- PAMUO（2027-01-01 ユーザー依頼「ラッシュ型・ジンベエザメ・技は全部専用」、見た目は獣人の案を選択）: 名前は「ぱむお」（ユーザー決定。最初の仮の名前 KINTANA から変更）、画面は英字の PAMUO。体力92・飛び道具なし。
  キャラ固有の技は `chars[c]` の `"moves"`（`Fighter.MOVES` より先に見る。`move_data()`）、`"specials"`（コマンド名 fireball/upper/slide/flip/super/super2 → 技。末尾 `_` は強さ l/m/h がつく。`_try_own_special()`）、`"poses"`（poses.gd `SETS`）、`"hp"`（`max_hp()`）、`"cmds"`（cmdlist.gd `OWN_ROWS`）、`"sprite_only"`（従来描画がないので常にドット絵）。
  専用の技データの項目（dash / step / launch / hurt / pull / next / go / string / cost など）の意味は pamuo.gd の先頭。処理は `_own_move_step()`。**次の専用キャラもこの仕組みで足せる**
  236P 突進（中に K で `rush_stop`）、236K すべり込み（下段・玉をくぐる）、623P 頭突き、214K 尾びれ宙返り（中段）、236236P `star1`〜`5`、236236K `gulp1`〜`2`（吸い寄せ）。時間切れの判定は体力の割合で比べる。
  **弱P・中P のヒットは +4 まで**（中P は踏み込むので、+5 以上にすると中P が自分につながり続け永久コンボになった。`test_pamuo part=3/4` で確認）。CPU は ai.gd の `_rush_confirm` / `_rush_approach`（REN・TORA の乱数の消費順は変えていない）。
  見た目は**ユーザーのジンベエザメのぬいぐるみ「ぱむお」がモチーフ**（2027-01-02 に写真4枚。リポジトリには入れていない）: 鮮やかな青に大きな白い丸模様（`spot()`）、丸くて平たい頭、口の前のふちと腹が白、口の中はピンク（歯なし。素材 HAIR）、黒いビーズの目、水色の刺しゅうのえら（BELT。布と帯も同じ水色）、先の丸い背びれ2枚と尾びれ。体つき・紺のパンツ・手足の布は獣人の案のまま。
  色は palette.py の BASE と main.gd の `pals` の先頭を同じにする。`pals` の hair（口の中）は9色とも同じピンク
  ポーズ・絵は `tools/sprites/pamuo.py` を直して `python tools/sprites/build.py pamuo`。キャラが増えたので通信の `PROTO` は 3
## 技・フレームの決まり
- `MOVES` の `s` = 発生前フレーム、`a` = 持続、`r` = 硬直、`box` = 攻撃判定 [x, y, w, h]（右向き基準）
- `lvl`: mid / low（しゃがみガードのみ）/ high（立ちガードのみ）。`kd` = ダウンを奪う
- 体力は `Fighter.MAX_HP = 100`。ダメージはこの100を基準にする（弱3前後、中6前後、強9〜10、必殺7〜14、超必殺25）
- 攻撃ボタンは6個（lp mp hp lk mk hk）。技名は `st_` / `cr_` / `j_` + ボタン名。同時押しは強い方が優先（`BUTTONS` の順）
- フレームはストリートファイターの道着キャラ（リュウのウル4・スト5・スト6）の中央値が基準（2026-12 にユーザー承認済み）。
  発生・持続・硬直・有利フレームを変えるときは、この基準から大きく外れないようにする
- コマンド: 236P 飛び道具、623P 対空（無敵あり、`upper_l/m/h`）、236236P 超必殺（ゲージ MAX）。必殺技は使ったパンチの強さ（`move_str`）で性能が変わる
  （`FIREBALL_SPEED` / `FIREBALL_RECOVERY` / `UPPER_VEL` / `UPPER_LANDING`）
- のけぞり・ガード硬直は `stun` フレームちょうど（被弾フレーム H の後、H+1〜H+stun が硬直、H+stun+1 から行動可）。
  解除条件は **`if stun < 0`**（`<= 0` にすると硬直の最後のフレームの当たり判定より前に解除され、そのフレームに当てた技が
  コンボにならずガードもされる。2026-12-04 に `<= 0` で基本の4ヒットが2ヒットになることを確認して戻した）。
  これで有利 = hs − (a − 1 + r)、「有利 ≥ 次の技の発生（s + 2）」ならつながる（一般的な格ゲーの数え方）。
  ※「`is_actionable()` になるまでのフレーム数」で測ると、攻撃側は最後の硬直フレームの終わりに idle になるため、
  やられ側が1フレーム多く見える。これは正常。つながるかどうかは実際に技を当てて確かめる
- 特別チェーン: `cr_lk` がヒット／ガードしたら、しゃがみ入力＋弱Pで `cr_lp` にキャンセルできる（コアコパ）
- コマンド表: `scripts/cmdlist.gd`（トレーニング設定の「COMMAND LIST」から開く。A/D でページ、Esc/J で閉じる）。2ページ（2026-12-20 ユーザー依頼で整理）：0＝キャラクターの技（自分と相手を左右に並べ、特殊技・必殺技・超必殺技のコマンドと名前だけ。`CHAR_ROWS`）、1＝共通システム（投げ・ステップ・受け身・SUB ゲージ技など、コマンド・名前・1行の説明。`SYS_ROWS`、10行まで）。仕組みの説明（カウンター、エアリセットなど）は載せない。
  文言は cmdlist.gd 内に4言語（英日韓中）で持ち、技名は `Loc.t(キャラの fb_name 等)`。**技・システムを追加・変更したら、この表も更新する**。
  確認用の起動オプション: `-- --training --cmdlist=ページ番号(0-1) --lang=言語番号(0英 1日 2韓 3中、保存しない)`
  コマンド欄はデータをテンキー数字で書き、描画時に `_draw_cmd()` が数字1〜9を矢印アイコン（5は N）に変換する。コマンド欄に方向以外の数字を書かない（回数は全角「２」や英単語）。
- コンボ補助（2026-12-08、ユーザー依頼「つながりやすく、バランスは崩さない程度に」）: main.gd `_apply_attack` のヒット時のみ
  - `LINK_LENIENCY`=1: 地上通常技（st_/cr_）のヒット時、のけぞりを表の hs + 1 にする（遅押し猶予 +1F。ガード硬直は表どおり）
  - `HIT_PUSH_SCALE`=0.6: ヒット時の押し戻し距離を 0.6 倍（ガード時は 1.0 のまま）。強攻撃→弱攻撃が届かなかった問題の対策
  - 表（MOVES）の数値はリュウ基準のまま触らない。猶予の実測は「次の技のボタンを1回だけ押すタイミングを1Fずつずらす」テストで行う
- `st_lp` / `cr_lp` は発生4F（s 2）・ヒット +4。発生4Fの技に猶予1Fでつながる。`st_lk` は発生5F・+2 なので目押しの中継には使えない。
  基本の4ヒット: cr.LK → cr.LP（特別チェーン）→ st.LP（目押し・猶予1F）→ 623+P。弱攻撃からの飛び道具はつながらない
- ジャンプ攻撃は持続が有限（`a` フレームだけ判定が出て、着地まで残らない）。超必殺は `inv` 8（1〜8F 打撃・投げ無敵）
- 押し合い: `_push_apart(prev_x)` はダウン中も有効。地上では前フレームの左右関係を保ち（通り抜け・入れ替わり防止）、
  片方がダウン中なら、立っている側が押してダウン側を運ぶ（1フレームに押す側の歩き速度 × `DOWN_PUSH_RATE`=0.45 まで、残りは押す側を押し戻す）。
  どちらかが空中のときは今の左右関係を使う（めくりは可能）
- 画面端の相手への飛び込み（2026-12-24 ユーザー依頼）: main `_hold_corner_side(prev_x)`（`_push_apart` の直前）。相手と壁の間が `MIN_SEP`(24) 未満なら、空中の攻め側は相手を越えられず手前に着地する（めくりも不可）。
  止めるのは攻め側自身の動きだけで、相手がこのフレームに壁から離れる向きへ動いていれば（歩き・前ジャンプ・前受け身など）何もしない。高さ `CORNER_TOP`(68)〜46 で間隔を 0→24 に広げて、なめらかに手前へ滑らせる。テスト `test_corner`
- キャンセル: 地上通常技（`st_*` / `cr_*`、`_is_normal()`）はすべて、ヒット・ガード時に必殺技でキャンセル可（持続終了後8Fまで）
- ヒットストップ・超必殺の暗転中も、人間の入力は `feed_input(inp, false)` で履歴とバッファに記録する（バッファは減らさない）
- コマンド判定は `_runs()`（直近の方向から 5 と連続重複を除いた列）の末尾で行う。
  対空は `UPPER_MOTIONS`（623 / 636 / 63236 / 6323）、飛び道具は末尾 236。前歩き＋236 は [6,2,3,6] になり飛び道具になる
- 対空技の攻撃判定は前方に広く（box x 4〜42 付近）、弱・中通常技からキャンセルでつながる
- ステップ: 66 で前ステップ（16F・約44）、44 でバックステップ（20F・約46、出始め6F打撃無敵＋投げ無敵）。
  `_double_tap()` は間に 5（ニュートラル）だけを挟んだ2回入力のみ認める。CPU は入力の "dash": "f"/"b" で出す
- トレーニングのゲージ設定は 0=AUTO REFILL（初期値。開始時満タン、使用後60Fで満タン）/ 1=ALWAYS MAX / 2=NORMAL
- 投げ: 弱P＋弱K（2F以内のずれ可。弱攻撃の出始め2Fなら投げに切り替え）。立ち状態のみ。後ろ入れで後ろ投げ。
  `MOVES["throw"]`（発生4・持続2・硬直20）、射程 `THROW_RANGE`、ダメージ `THROW_DMG`、投げ抜け `TECH_WINDOW`。
  つかみ判定は main の `_check_throws()`（打撃判定より先）、投げ抜けは `_check_tech()`、投げ飛ばしは `_throw_land()`。
  投げられない状態: 空中・無敵・のけぞり/ガード硬直・ダウン中、硬直明け3F・起き上がり後4F（`throw_protect`）
- フレームメーターの STARTUP は「最初の持続フレーム」で表示する（`s + 2`）。ヒットストップ中のフレームは数えない
- リーチ（box の x + w）も弱 < 中 < 強、キックは同じ強さのパンチより長い（立ち: 弱P30 中P36 強P42 / 弱K35 中K41 強K46）。
  ポーズの手足の先端も、だいたいこのリーチに合わせる
- やられ判定: 立ち Rect2(-12,-68,26,68)、しゃがみ Rect2(-13,-48,30,48)、空中 Rect2(-12,-66,25,52)。押し合いの最小間隔は24（MIN_SEP）
- コンボ表示: `combo_disp[攻撃側]` に 2ヒット目から「N HIT COMBO」を画面端（y=92）に小さく表示。トレーニングで入力履歴が出ているときは x=90 にずらす
- 技の数値を変えたら README.md の「弱・中・強の違い」の表も更新する
- カウンターヒット（2026-12-10 承認）: main.gd `_counter_kind(v)` で被弾側の状態から判定。`"nc"` = 攻撃の発生〜持続中（move_t <= s + a）、
  `"sc"` = 攻撃の硬直・攻撃後の着地硬直（`recovery_land`）・`roll_caught`。効果は `COUNTER_HS`（+2 / +4）、`COUNTER_DMG` 1.2、
  `COUNTER_STOP`、`COUNTER_METER`（sc +5）。kd の通常技（cr_hk）が sc なら受け身不可（`no_tech`）。打撃の相打ちでも両方判定できるよう、
  `_check_hits` で当てる前に判定する。表示は `counter_disp`（y=80）。トレーニングの COUNTER HIT は `tr.forced_counter()`（最初の1発のみ）
- ジャンプ予備動作（2026-12-10 承認）: `PREJUMP` = 4。`"prejump"` 状態で4F地上（ガード不可・投げられる・`throwable()` に含む）、
  押したフレームを1F目として5F目に `_launch_jump()`。方向は離陸の瞬間の入力（上が入っていなければ押したときの方向）
- 起き上がり（2026-12-10 承認、入力は 2026-12-10 ユーザー依頼で変更）: ダウン（`"down"`）の 1〜`RISE_WINDOW`(14)F に、**攻撃ボタンのどれか2つ**
  （`RISE_PAIR`=3F以内のずれ、`btn_age`）の入力があれば受け身。2つ押しは `rise_buf`(`RISE_BUF`=16F) だけ先行入力として残る（空中でも可。
  ダウン前＝juggle 以外で食らったときは消す）。方向は相手に対する前後で判定（4/1=後ろ、6/3=前、5/2=その場。受け身開始時の方向、
  ニュートラルなら押した瞬間の方向）。ボタン1つでは受け身にならない。CPU は `inp["rise"]` で直接指定。
  `RISE_DOWN`（なし34 / quick 24 / back・fwd 30）+ `GETUP_FRAMES`(15) → 着地から 50 / 40 / 46 / 46F で行動可。
  受け身の入力が早くても、転がりは `ROLL_BEGIN`(14F) まで横になったまま待ってから始まる（`roll_start_t` = max(入力F, ROLL_BEGIN)）。
  転がりは `_roll_step()` で ROLL_BEGIN〜ROLL_END(30F) にイーズイン・アウト（back 60・fwd 70、移動は差分で walls/押し合いが効く）。
  見た目は poses の "roll"（丸まった姿勢）を `_animate()` で `ROLL_CENTER` 中心に1回転させる（前受け身＝前転、後ろ受け身＝後転）
  前受け身中（`rolling_fwd()`）は `_push_apart` と壁際の押し出しを止めて通り抜けさせる。受け身不可ダウン: 投げ・超必殺（projectile の "hard"）・sc の kd 通常技。
  CPU は `inp["rise"]`（"quick"/"back"/"fwd"）で直接指定（ai.gd、ダミーは `tr._wake_choice()`）
- ロールキャッチ（2026-12-10 変更）: main.gd `_check_roll_catch()`。前受け身の開始フレームを0として、バックステップ開始が −`ROLL_CATCH_PRE`(4)〜+`ROLL_CATCH_POST`(4)、
  まだ通り抜けていない（`roll_crossed` false）、距離 `ROLL_CATCH_RANGE` 以内なら成立。前転は止めずに `roll_caught` フラグを立て、
  `roll_carrying()` の間は通り抜けをやめて `_push_apart` でバックステップ側を押して一緒に下げる（入れ替わらない）。バックステップは最後まで動く。
  前転が終わったら状態 `"roll_caught"`（`ROLL_CATCH_STUN` 32F、投げ可・被弾は sc）。有利は約 +29F（実測）
- 録画（トレーニング）: F1 で `tr.rec_state` 0→1（準備：1P の入力でダミーを操作、1P は無入力）→2（録画）→0。最大 `REC_MAX` 600F。
  1フレームごとの入力を x だけダミーの向き基準で保存（再生時に今の向きで戻す）。ヒットストップ中のボタンは `rec_pending` に貯めて次のフレームに入れる。
  F2 で再生（`play_mode` ONCE / LOOP）。R のリセットで再生位置を先頭に戻す
- ゲージの持ち越し（2026-12-11 ユーザー依頼）: パワーゲージは毎ラウンド0から（`_start_round`、トレーニング以外）。SUB ゲージは持ち越す
- 超必殺技でのゲージ回収なし（2026-12-18 ユーザー依頼）: 技データの `"super": true`（upper_s と超必殺の弾）を当てる間は `super_hitter` が攻撃側を指し、`_gain()` が攻撃側に0を返す。受けた側の増加は従来どおり
- パワーゲージ2本（2026-12-11 ユーザー依頼）: `METER_STOCK`=50。236236P の super は100（2本）を全部使う、236236K の Lv1 超必殺技 `upper_s`（仮、強化昇龍:
  move_str "s"、`UPPER_VEL/UPPER_LANDING["s"]`、hard ダウン）は50。super イベントに "lvl"（1/2）、名前は `super2_name`。HUD: 長さ `GAUGE_W`(110) のバー（画面端から `GAUGE_X`）、真ん中に節（区切り線）、外側の端に少し重なる大きい丸（`MAX_R`、MAX で点灯、SUB とパワーの間の高さ）。文字ラベルなし（ユーザーのイメージ図どおり）。
  ゲージ（パワー・SUB）は画面中央側から外へ溜まる（`_fill_from_inner`）。SUB はパワーゲージの上の中央寄り半分（長さ GAUGE_W/2）
- 上中下段（2026-12-13 ユーザー依頼、SF方式）: `MOVES` の `lvl`。"mid"＝上段（両ガード可）、"high"＝中段（立ちのみ）、"low"＝下段（しゃがみのみ）。地上の中段は 6+中P の `ov_mp`（発生20F、ヒット +5（2026-12-20 ユーザー依頼で hs 21→24）・ガード −4、キャンセル・目押し補助の対象外、空中ヒットはエアリセット）。トレーニングの「攻撃属性」は `tr.last_lvl` / `LEVEL_INFO`。CPU は中段に 35% でしゃがみガードしてしまう
- ジャンプキックの役割（2026-12-31 ユーザー依頼、2キャラ共通）: `j_mk`＝片足を折りたたみ、もう片足を伸ばす飛び蹴り（めくり可）。`j_hk`＝ひざを引き上げ、もう片足を体の下にたたみ、上体を後ろへ倒しながら足を前へまっすぐ突き出す飛び蹴り（ユーザーの2本目の参考動画の形。前の足のかかと落とし、後ろ足を頭上から回す蹴りは不採用）。リーチ最長（46、以前40）でめくり不可（box の左端 16 は相手のやられ判定より前なので、飛び越えた後は当たらない。左端を体側へ戻さないこと）。
  大K の絵は `MOVES` の `"anim"`＝[その move_t まで, ポーズ] の列（jhk1・2 ひざ上げ → jhk3・4 突き出し → jhk 当たる形を持続の間ずっと保つ → jhk5・6 脚を下ろす。見た目だけ。`shown_pose()` は補間せずこの列をそのまま出す。`pose_name()` が p1/p2 より先に見る）。発生・持続・ダメージは変えていない。テスト `test_jumpkick` / `shot_jumpkick`
- めくり（2026-12-18 ユーザー依頼）: `j_mk` の box を背中側(-18)まで伸ばした（`"cross": true`）。ガード方向は `can_block(lvl, away)` で、`facing` ではなく今のレバーの画面方向 `jg_x` が攻撃側から離れる向きかで判定（main が `dir` を渡す）。CPU は plan の `read` で読めたときだけ逆ガード。めくりが当たった／ガードされたとき（攻撃側が空中で相手から離れる向きに動いている）は、攻撃側の横速度×`CROSS_DRIFT`(0)、押し戻し×`CROSS_PUSH`(0.5)。着地距離は約52〜60→27〜33
- ジャストガード：`fighter.is_just_guard()`。後ろ方向の新しい入力から `JG_WINDOW`(5F) 以内。`JG_LOCK`(15F) 以内の押し直しは無効、成功で解除。硬直 `JG_STUN`(-4F)、押し戻し `JG_PUSH`(0.5倍)、削りなし。時間は実フレーム（ヒットストップ中も進む）、方向は画面基準（左右入れ替わりを入力扱いしない）。CPU・ダミーは `inp["jg"]` で指定（CPU の割合は ai.gd `JG_RATE`）
- SUB ゲージ（2026-12-11 ユーザー依頼）: 攻められ続ける展開を切り返すための守りのゲージ（1本技＝リセットストライク。2本・3本は未定）。`fighter.meter2`（0〜100）、main `_gain_sub()`。
  守りの行動と被ダメージで溜まる：被弾 `SUB_HURT`(1/発、投げ含む) ＜ ガード `SUB_GUARD`(2.5/発) ＜ 投げ抜け `SUB_TECH`(6、抜けた側のみ。同時投げは0) ＜ ジャストガード `SUB_JUST`(12)。順番は守ること（2026-12-18 に全体を少し下げた）
- リセットストライク（2026-12-18 ユーザー依頼、SUB 1本）: `MOVES["sub_rev"]`、強P+強K（同時押し `sub_buf` か、長押し `sub_hold`＝main の `inputs[i]["srhold"]`。2026-12-18 にダウン中・ガード中の長押しに対応）。同時押しは `SUB_BUF`(10F) 残り、juggle/down/getup の間は減らない（ダウン中に押せば起き上がりで出る）。地上で強P+強Kを同時押しした瞬間は立ち強Pを出さず待つ（`_ground_control`）。ダウン中の強P+強Kだけの同時押しは受け身にしない。ブロック硬直中か起き上がり直後 `WAKE_SUB`(4F) のみ（`_try_sub_rev`、step の match 前で開始し move_t=-1）。発生3F、`strike_inv`（打撃・弾のみ無敵。超必殺 `"super"` と投げは通る。すり抜けた弾は `passed`）、`ground_only`、ダメージ0、hard ダウン、`blow` で吹き飛ばし＋着地まで invuln。ヒット時は攻撃側の硬直に `hit_r`(36) を追加して「前ステップ1回で −2F」（2026-12-18 に踏み込み `vel.x` 3.5→5.5・判定幅 32→44 に拡大。キャラ中心の距離80まで届く（以前64）。ヒット後の前ステップ後距離 約31→24、ガード後距離 約38→30）。ガード時 −6F（bs14, r18）。開始時 main `slowmo`（2026-12-18 改訂: Vリバ風に溜めだけスロー。`SUB_SLOW` 24 実フレームを `SLOW_STEP` 12 で1回進める＝溜めのゲーム2F分、持続の1F目から通常速度。スロー中は `Fighter.anim_slow`=`SLOW_ANIM` で姿勢の補間も遅くする）。音は開始時 "slowin"、持続1F目に "subrev"。スロー中は `gray`→`gray_rect`（画面読みのモノクロシェーダ）で白黒。描画はワールド層 `world`（z -1、`_draw_world`：ステージ・キャラ・弾・エフェクト・花びら）→ `gray_rect`（z -1）→ main 自身の `_draw`（HUD・メニュー）の順なので HUD は色のまま
- ファントムステップ（2026-12-18 ユーザー依頼、SUB 2本 `STEP_STOCK`）: 中P+中K（`step_buf`、`STEP_BUF` 4F）、通常時のみ（`_ground_control`、必殺技の次・投げの前）。2026-12-20 から方向は4（後退）か6（前進）のみ。他の方向の中P+中Kは通常技。中Pや中Kが1〜2F先に出た場合は `_attack_step` で move_t<=2 なら置き換え。ゲージ不足なら通常の中P。state "qstep"：`STEP_STARTUP` 4（2026-12-20 ユーザー依頼で発生を追加。1〜3F目は溜め・無敵なし・pose "crouch"、event "qstep_start"）、`STEP_FRAMES` 14F 移動（`_qstep_mv()`、4〜17F目に移動・mv==1 で invuln=14 → 4〜17F無敵、event "qstep"（音・表示）もここ。硬直18〜27F、全体27F・28F目から行動）（`STEP_SPEED` 11 の直線減速＝約82、`invuln` で打撃・弾・投げ無敵、`passing_through()` で main の `_rolling_through` が押し合いを切る→すり抜け、最終移動Fで `_face`）、続いて `STEP_RECOVERY` 10F（throwable のリストに qstep を追加、invuln 0 なので投げ・打撃とも通る）。残像は `ghosts`（2Fごとに記録、10Fで消える）を main `_draw_world` で `draw_ghost`（骨格を pal["fx"] 半透明の線で）。event "qstep"→ sfx "qstep"・土煙・counter_disp "ps"＝"PHANTOM STEP"。AI は SUB 2本で飛び道具が110以内に来たら `STEP_RATE`(0.3)×skill で前へ使う。
- タイムストップ（2026-12-20 ユーザー依頼、SUB 3本 `TS_STOCK`）: 22（下下）＋強P+強K（2026-12-20 変更。`sub_ts`＝押した瞬間に `_down_down()`＝直近 `TS_MOTION`(20)F に下(1/2/3)の押し始めが2回、CPU は `inp["ts"]`）。以前は「前以外＋強P+強K」でリセットストライクが前＋強P+強Kだったが、キーボードによっては D+O+L の3つ同時押しが読めず（ユーザーの動画で HK が届かない）、リセットストライクは方向不問に戻した（ガード中・起き上がりは 22 付きでもリセットストライク）。SUB 3本ないときの 22+強P+強K は普通の強P。`_ts_input()`、通常時（`_ground_control`）と、地上の通常技・必殺技が接触後 move_t<=s+a+8 のキャンセル、強P/強Kが1〜2F先に出た場合の置き換え（`_attack_step`）。move "tstop"（s2 a1 r8、判定なし）、event "tstop" → main で freeze=`TS_FLASH`(30)、`tstop`=`TS_FRAMES`(60)、`tstop_victim.frozen`=true。frozen の間 main は step を呼ばない（タイマー・硬直・移動すべて停止）、hitbox()/投げ/飛び道具も無効、can_block=false（必ず当たる）、throwable=false、押し合いで動かない、ダメージ×`TS_DMG`(0.8)。見た目（2026-12-20 ユーザー依頼）: 暗転〜停止の間は背景だけ白黒（`gray`、4Fでフェードイン）、キャラ・弾・エフェクトは色のまま（`_split_fg()` の間は `_draw_battle` を `gray_rect` の上の `fg` ノードで描く。揺れは `world_shake` で共通）。止められた側も色はそのまま。HUD にタイマー下のバー。終了 `_end_tstop`（音 "tresume"、KO・ラウンド終了・リセットでも解除）。AI: 通常技ヒット後 `TS_RATE`(0.15)×skill。
  `SUB_SEGMENTS`(3) 本に分割表示（33.3ずつ、ラベルは本数）。HUD はパワーゲージの右（`_draw_meter2`）。トレーニングは POWER GAUGE 設定に従う
- エアリセット（2026-12-10）: 空中の相手（juggle 以外）に通常技・ジャンプ攻撃が当たると state "air_reset"（着地まで当たり判定なし、着地後 `AIR_RESET_LAND`=3F の land）。
  必殺技・飛び道具・超必殺技・kd 技・落下中の対空技への攻撃はこれまでどおり juggle（ダウン）。判定は main `_apply_attack`
- 最初の画面（2027-01-01 ユーザー依頼）: 起動直後は `menu_page` "start"（ロゴと点滅する「GAME START」だけ。どの言語でも英語）。Enter・攻撃ボタン・パッド×で "home"（モード選択）へ、"home" で Esc / ○ を押すと戻る。試合後やオプションからは "start" ではなく "home" に戻る
- タイトルの階層メニュー（2026-12-24 ユーザー依頼）: main `MENUS`（"home"＝BATTLE / TRAINING / OPTIONS、"battle"＝OFFLINE / ONLINE、"offline"＝VS CPU / VS 2P / CPU VS CPU、"training"＝TRAINING / COMBO DOJO / REPLAY、各サブに BACK）と `menu_page`。画面を出て戻るときは `mode = "title"` を直接書かず `_to_menu(ページ)`（カーソル位置を `menu_pos` に記憶、training / demo を消す）。試合後の「タイトル」などの `_to_title()` は home へ。コンボ道場は `MENU_SOON`（薄い色＋「今後実装予定」、決定しても開かない）。実装したら `MENU_SOON` から外して `_menu_confirm` に行き先を足す。テスト `test_menu` / `shot_title`
- 再戦（2026-12-20 ユーザー依頼）: VS CPU / VS 2P の `"matchend"` で `END_MENU_T`(90F) 後に `_update_end_menu()`（`END_ITEMS` REMATCH / CHARACTER SELECT / TITLE、`end_idx`、1P・2P どちらの入力でも可、Esc・パッド○でタイトル）。REMATCH は `_start_match(sel[0], sel[1])`（CPU のキャラも同じ、設定は読み直し）、CHARACTER SELECT は前回の `sel` のまま選択画面へ。デモは従来どおり。テスト `test_rematch` / `shot_rematch`
- キャラ選択画面の配置（2026-12-20 ユーザー依頼）: 画面中央にキャラの箱を平行四辺形（`SEL_BOX`・`SEL_SLANT`=-12＝上辺が左へずれる向き、`_draw_slant`）で横に並べ、1P のキャラを左下（`SEL_P1_FEET`）、2P（CPU・ダミー）を右上（`SEL_P2_FEET`、左向き）に大きく描く（`_sel_fighter(side)` がキャラ・色違いの変化で作り直す）。2P が未定のときは「?」。技の表示はなし
- 選択画面の顔絵（2027-01-02 ユーザー依頼）: 中央の箱は、ゲーム中のドット絵（立ちの1コマ目・1番目のカラー）の顔部分を拡大して切り出したもの。main.gd `_face()` が `art/<キャラ>.dat` からその場で作るので、絵を直せば顔絵も変わる。拡大率と位置は `FACE_VIEW`（名前がなければ標準値）。選んでいないキャラは暗くする。専用に描いた顔絵はユーザーが不採用。左下・右上の大きいキャラは、カラーを選ぶときに服の色が見えるよう全身のまま
- 自分の目印（2027-01-02 ユーザー依頼、どの言語でも英語）: 体力バーの中（画面端側）に YOU（`_draw_you_tag`、試合中ずっと）。頭上の YOU と矢印（`_draw_you_marks`、見た目だけ）は各ラウンドの開始前だけ出し、試合が始まったら `YOU_FADE`(60F) で薄くして消す。どちら側かは `_my_side()`（CPU対戦・トレーニング＝1P、オンライン＝`net.side`、ダミー録画中＝2P、VS 2P＝バーには出さず両方の頭上に P1 / P2、デモとリプレイ＝なし）。テスト `shot_you`
- キャラ選択の手順（2026-12-20 ユーザー依頼）: プレイヤーごとに `sel_step` 0 キャラ → 1 カラー（A/D で9色、`COLORS`、`chars[c]["pals"]`、`sel_col`。同じキャラで相手が決めた色は×で選べない `_sel_col_taken`）→ 2 ボタン確認（今の攻撃ボタンの割り当てを表示し、「決定」か「ボタン設定を変える」＝そのプレイヤーのキー設定画面 `kc.player`）→ `sel_done`。トレーニングのダミーはカラーまで。Esc / Backspace / パッド○で1段階戻る（何もなければタイトル）。CPU はキャラと色をランダム（1Pと同キャラ同色は避ける）。`_start_match(c1, c2, col1, col2)`（色は省略可：-1 なら 0、同キャラの2Pは別の色）、再戦も同じ色。テスト `test_select`
- ステージ（2026-12-24 ユーザー依頼「あと2ステージ、日本テイストではないもの」）: main `STAGE_NAMES`（SUNSET TEMPLE / FROZEN FJORD / NEON ROOFTOP）、`stage_objs`、`set_stage(i)`、`stage_i`。**見た目だけで試合の結果には影響しない**（`SIM_VARS` に入れない）。
  追加ステージは起動時に `stage_thread` で絵を作り（計約0.35秒）、使うときに `_stage_wait()` で受け取る。`_build()` はスレッドで動くので Image だけを作り、テクスチャは最初の `draw` の `_upload()` で作る。動く部分は `frame` から計算し、状態も乱数も持たない（巻き戻しでちらつかない）。`draw_front()` が手前の天気（雪・雨）、false なら main の花びら。
  選択画面は mode "stage"（`_update_stage_select` / `_draw_stage_select`、`stage_cur` 3 = RANDOM、背景がプレビュー）。キャラ選択の後に入り、試合開始は必ず `set_stage()` → `_start_match()`。再戦は同じステージ、タイトル（`_to_menu`）は 0 に戻す、CPU観戦は毎試合ランダム。リプレイは `rp_head["stage"]`（ない古いものは 0）。オンラインはホストが READY の前に選び（`net_stage_step`）、"sel" と "start" に "stage" を入れる（なければ 0 なので `PROTO` は変えていない）。
  追加するとき: stage_layers.gd を継承して `_build` / `draw` を書き、`STAGE_NAMES`・`stage_objs`・`stage_thread` と loc.gd に足す。起動オプション `--stage=0〜3`。テスト `test_stage` / `shot_stage`。stage_layers / fjord / neon はライト版と同じファイル。
  描画の重さ（2026-12-25 計測）: `draw_polygon` や三角形メッシュは1回ごとに GPU への転送が起きて重い。光は `_glow`・`_fade`（用意した画像を貼る）を使い、毎フレーム形が変わるものは1つのメッシュにまとめ、ゆっくり動くものは数フレームごとに作り直す（`frame` から決まる形にする。オーロラ・床の反射は3Fごと）
- ステージごとの BGM（2026-12-24 ユーザー依頼）: 曲番号＝ステージ番号。1（music.gd `_fjord`）は D ドリアン・6/8・118BPM・24小節、2（`_neon`）は E マイナー・138BPM・16小節。`LOUDNESS` で音量をそろえ、余韻とエコーは先頭に回り込ませてループをつなぐ。
  合成は約7秒かかるので起動時に sfx の `music_thread` で行う（終了時は `Music.cancel` で打ち切り）。main が毎フレーム `sfx.want_tune(_stage_tune())` を呼び、変わったら `FADE`(18F) で消してから次の曲。まだできていなければ前の曲のまま待つ。RANDOM のプレビュー中は曲を変えない。テスト `test_music`（`-- --wav` で tests/shots/ に3曲を書き出し）
- 試合用の乱数（2026-12-20、オンライン準備）: main の `sim_rng`（試合開始 `_start_match` で `match_seed` をシードに。`next_seed` >= 0 ならその値＝リプレイ・テスト用）。試合に影響する乱数（ai.gd の `rng`、training.gd の `rng`、CPU・ダミーの投げ抜け）は必ず `sim_rng` を使う。画面揺れ・エフェクト・花びら・音などの見た目は従来のグローバル `randf()`。**試合に影響する処理にグローバルの randf/randi を使わない**。確認は `tests/test_determinism`（全行 first diff = -1）
- 10ビット入力（2026-12-20、オンライン準備）: main `IN_BITS`（l r u d lp mp hp lk mk hk）。`_poll` が `_raw()` を `pack_input()` で `in_bits[i]` にし、キャラ用の項目（x, y, 6ボタンの押した瞬間, srhold, special）は `unpack_input(in_bits, prev_bits)` で作る（メニュー用の p / b / up 等はそのまま `inputs[i]` に追加）。リプレイ・オンラインはこの10ビットを記録・送信する。テストは従来どおり `main.inputs` を直接書いてよい。確認は `tests/test_inputbits`
- リプレイ（2026-12-20 ユーザー依頼）: scripts/replay.gd。VS CPU / VS 2P / CPU VS CPU の試合を `_start_match` で記録開始（`rp_recording`、`rp_head`＝キャラ・色・ROUNDS/TIME の idx・`match_seed`・CPU の skill）、`_update_game` の `_rp_frame()`（一時停止の処理の後、`mode_t += 1` の前）で毎ゲームフレーム、人間側がキャラに渡す入力を `Replay.pack_sim`（11ビット：方向4・6ボタンの押した瞬間・srhold）で `rp_frames` に2バイトずつ追加。`"matchend"` になった瞬間に `_rp_save()` で user://replays に JSON（frames は zstd＋base64）。最新10試合＋デモ2試合を残す（`KEEP` / `KEEP_DEMO`）。起動オプション付き（--demo 等）は user://debug_replays、テストは `Replay.DIR` を変える。
  再生: タイトルの TRAINING → REPLAY → mode "replays"（`_update_replays` / `_draw_replays`）→ `start_replay(d)`（`next_seed` と設定を戻し、CPU 側は同じ skill の AI を作り直す。`rp_cfg` で終了時に設定を戻す）。`_update_replay_play()` が gk・入力を空にして `_update_game` を 0/1/2 回（一時停止・2倍速）。ESC か matchend から `RP_END_T` で一覧へ。**試合に影響する変更をすると古いリプレイは再現しない**（バージョン管理は `Replay.VER` のみ）。確認は `tests/test_replay`（全行 first diff = -1）、画面は `shot_replay`
- 状態の保存と巻き戻し（2026-12-20、オンライン準備）: main `save_state()` / `load_state(s)`（VS の試合用、トレーニングは未対応）。中身は main の `SIM_VARS`（試合の変数＋カメラ `cam` `cam_y` `Z` `VIS_W`。**弾は画面外で消えるのでカメラも試合の一部**）、Fighter 2体の全変数（scripts/snapshot.gd が `get_property_list` で自動収集、`data` `pal` `move` は参照のまま）、CPU の変数（`rng` `skill` 以外）、`sim_rng.state`。約13KB、保存・復元とも約0.11ms（このPC）。**main に試合の状態を持つ変数を足したら `SIM_VARS` にも足し、`_start_match` か `_start_round` で必ず初期化する**（前の試合の値が残るとオンラインで誤って DESYNC と出る。`tests/test_stale` で確認）（Fighter・AI の変数は自動）。確認は `tests/test_rollback`（毎フレーム8F戻してやり直し、全行 mismatch -1 / differs -1）。`proj_id` とアナウンスは `_start_match` で初期化
  巻き戻し中の演出（2026-12-20）: `match_f`（試合のゲームフレーム番号、SIM_VARS）。`_update_game()` は `_update_game_frame()` を包み、フレームの初めに `sfx.begin_frame(match_f)`、終わりに `sfx.frame_key = -1`。sfx.play はゲームフレーム中なら「フレーム番号＋音の名前＋そのフレームで何回目か」で一度鳴らした音を覚え、同じフレームをやり直しても鳴らさない（新しく増えた音は鳴る。120F より古い記録は捨てる。`_start_match` で `sfx.reset_heard()`）。エフェクトの seed は `match_f` から作る（randi を使わない）。観客の歓声 `stage.excite` も save_state に含む。メニューの音はゲームフレームの外なので対象外
- オンライン対戦（2026-12-22 ユーザー依頼「ルームマッチのみ、離れていてもルームコードで部屋に入って対戦」。LAN の部屋一覧と IP 入力の画面は廃止）: タイトル BATTLE → ONLINE → `LAN_ITEMS`（CREATE ROOM / ENTER ROOM CODE / BACK）。scripts/netplay.gd（UDP、`PacketPeerUDP`、`GAME_PORT` 47701）。
  画面: mode "lan"（メニュー）/ "lan_host"（ルームコード表示、C コピー、失敗時 R 再試行）/ "lan_code"（コード入力。`_input` で文字、Ctrl+V 貼り付け。この間は M の BGM 切り替えを無効）/ "lan_join"（接続中、600F で「応答なし」）/ "lan_select"（各自キャラと色、両方 READY でホストが "start"＝id・seed・キャラ・色・ROUNDS/TIME を送る）→ `_net_start`（`net_on`、ai なし、リプレイ記録なし、ホストの設定を `net_cfg` で一時的に使う）。
  ホスト: `net.host()`＋`net.open_port()`（`UPNP` をスレッドで。ポートを開け外部 IP を取得、`poll_port()` が結果から `room_code` を作る。`close_port()` は `net.close()` と `_exit_tree` で）。開けない・共有アドレス（`is_shared_address`）なら "fail" で、LAN 側 IP のコードを出し「同じネットワークの中だけ」と警告。
  参加: `net.join_code(text)`。同じコードを家の中でも使えるように、ホストは `DISC_PORT` 47700 へ0.5秒ごとにコードのハッシュをブロードキャストし、参加側は一致する部屋が聞こえたらその PC に直接つなぐ。`BEACON_WAIT`(60F) 聞こえなければコードのアドレスへ "hello"（外部 IP へのループバックができないルーターが多いため）。"welcome" を返した相手を接続先にする。
  ルームコード `make_code(ip, port)`＝IPv4＋ポート48ビットを `CODE_MASK` で混ぜ2ビットのチェックを足して Crockford base32 の10文字（XXXXX-XXXXX）。`parse_code` は小文字・O/I/L・ハイフンなしと IP 直接入力（手動でポート転送した人用、画面には書かない）も受ける。
  **サーバーなしなので、両方の回線が UPnP 不可・共有アドレスだと離れてつながらない**（確実にするには中継サーバーが必要）。通信の形を変えたら `PROTO` を上げる。
  ロビー・選択・試合後のメッセージ（"sel" "start" "end"）は今の状態を数フレームごとに送り直す方式（消えても問題ない）。3秒受信がなければ切断。
  試合は `_update_net_match` → `net.tick(self, in_bits[0])`：自分の入力を `DELAY`(2)F 先のフレームに登録して直近 `INPUT_RESEND`(12)F 分を毎フレーム送る、相手の入力は届くまで最後の入力で予測、違ったら `load_state` してやり直し（`net_play` が gk・入力を差し替えて `_update_game`）、予測が `MAX_AHEAD`(8)F を超えたら待つ、`adv` の差で速い側が時々1F待って速度を合わせる。`CHECK_EVERY`(120)F ごとに確定したフレームの `state_hash` を交換して不一致なら "DESYNC" 表示。試合後は `END_NET_ITEMS`（再戦／キャラ選択／やめる）。ESC 2回で退出。
  テスト用の起動オプション: `--net-host`（ルーターに触らない。`--net-ip=IP` のコードの部屋、省略時 127.0.0.1）/ `--net-join=コードか IP` / `--net-bot`（自動操作、1試合で終了）/ `--net-rematch` / `--net-lag=N` / `--net-drop=0.1` / `--net-quick`（1本・30秒）。`--net-host --net-inet` は実際に UPnP でルーターのポートを開けるので自動テストでは使わない。やり方は tests/README.md、他に test_roomcode・test_roomentry・shot_online
- VS CPU のキャラ選択: `sel_row`（0 キャラ / 1 CPU LEVEL / 2 KEY CONFIG）。S/W で移動する任意の項目で、中央のキャラの箱の下に描く（`_select_settings` / `_draw_select_settings`）
- 全体設定（2026-12-10）: scripts/config.gd（static）。CPU LEVEL 1〜5 → `CPU_SKILL`（ai.skill。3 = 0.65 が以前の固定値）、ROUNDS（1/2/3本先取、最大 2N+1 ラウンド）、
  TIME LIMIT（30/60/99/なし=-1）、BGM/SE 音量 0〜10（`sfx.set_volumes`、10 = 元の音量）、キー割り当て `keys`（物理キーコード）と `pad`（攻撃ボタン、LT/RT は 100/101）、
  `pad_dev`（-1 自動・-2 なし・0〜 パッド番号）。言語と一緒に user://settings.cfg に保存（`Config.load_all / save_all`）。入力は main `_raw()` がここを見る
- フルスクリーン（2026-12 以前は F11 のみ。2027-01-01 ユーザー依頼「バーがない状態をデフォルトに」）: `Config.fullscreen`（初期値オン、OPTIONS の FULLSCREEN）。起動時に main `_ready` が全画面にする。書き出した exe は project.godot の `window/size/mode.template=3` で最初の画面（Godot のロゴ）から全画面。
  ただし `_player_launch()` が false のとき（テスト `-s`、`--` の後に起動オプションがある、エディタ内の表示）はウィンドウのまま。切り替えは `_input` の Alt+Enter / F11（ユーザーのノートPCは F11 が機内モード）。
  このとき `Config.save_fullscreen()` でこの項目だけ保存する（オンライン対戦中・リプレイ中は他の設定が一時的に変わっているので `save_all` は使わない）。全画面だと×ボタンがないので、最初の画面（"start"）の下に「ALT+F4: QUIT」を出す。テスト `test_fullscreen`
- キー設定画面: scripts/keyconfig.gd。main の `_input()` から生のイベントを渡す（キー割り当てに関係なく矢印・Enter・Esc で操作できる）
- 選んでいる項目の文字（2027-01-02 ユーザー依頼、全メニュー共通）: 黄色に光り、`Loc.ZOOM`(1.25) 倍まで `ZOOM_T`(9F) かけてズームし、外れると同じ動きで元に戻る。メニューの項目は `Loc.draw_text` ではなく `Loc.draw_zoomed` / `draw_zoomed_centered` に `Loc.zoom("項目ごとに違うキー", 選択中か, frame)` を渡して描く（枠からはみ出しそうなら `Loc.fit()` で抑える）。**新しいメニューもこれで描く**。テスト `shot_zoom`
- トレーニング設定のページ分け（2027-01-02 ユーザー依頼）: training.gd `PAGES`（"home"＝最初の画面、"dummy" ダミー設定、"display" 表示設定、"state" 体力・ゲージ・位置、"record" 録画・再生）、`menu_page`。項目は [文言, 設定のキー, 選択肢]、キーが `>名前` ならそのページを開く。Esc / ○ は1段階戻る（`menu_back()`）、開くたびに "home" から（カーソルは覚える）。**設定を足すときは合うページに入れる**（1ページ9項目まで）。テスト `test_trmenu` / `shot_trmenu`
- トレーニング（2026-12-10）: DUMMY WAKEUP の SPECIFIC MOVE（wake=5）+ REVERSAL MOVE（`REVERSAL` 表）。起き上がりの最後の3Fと最初に動けるフレームにボタン／special を入れ、
  着地から51F目（最速）に技が出る。START POSITION は `tr.start_position()` を `_start_round` で使う（R のリセットも同じ）
- 言語（2026-12-10）: scripts/loc.gd。`Loc.t("英語の文字")` で翻訳（キー＝英語の文字そのもの、表 `T` に [日, 韓, 中]）。
  描画は `Loc.draw_text / draw_centered / text_width`（ASCII だけならドットフォント、それ以外は SystemFont を 0.5 倍の変形で 2 倍解像度描画）。
  キャラ名は訳さない。新しい表示文字を足すときは `T` に3言語ぶん追加する。言語は user://settings.cfg に保存

## 操作
- 1P: WASD 移動、U I O = 弱中強パンチ、J K L = 弱中強キック、U+J = 投げ
- 2P: 矢印キー、テンキー 4 5 6 = 弱中強パンチ、1 2 3 = 弱中強キック（テンキーなしは 8 9 0 / , . /）
- メニューの決定は6ボタンのどれでも可（入力の "p" は「どれかの攻撃ボタン」の意味）
- Esc: ポーズ（トレーニングでは設定メニュー）、R: トレーニングで位置リセット、M: BGM、Alt+Enter（F11 も可）: フルスクリーン切り替え、Alt+F4: 終了
- トレーニング: F1 ダミー録画（準備→録画→停止）、F2 再生／停止
- F3（パッドは BACK）: キー設定をどこでも開く。開いている間は `_physics_process` がゲームを止め、閉じた後2F（`kc_hold`）も止めて Esc/Enter が漏れないようにする
- タイトルの OPTIONS で言語（ENGLISH / 日本語 / 한국어 / 中文）

## 確認方法（Godot のコンソール版を使う）
- Godot の場所（winget で入れた場合）:
  `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`
- エラー確認: `--headless --path "C:\2D格ゲー" --quit-after 600 -- --demo` を実行し、出力に ERROR / SCRIPT がないか見る
- 起動オプション（`--` の後に付ける）:
  - `--demo` CPU同士の対戦
  - `--training` トレーニングを直接開始（`--bot` で1PをCPU操作、`--boxes` で当たり判定表示、`--menu` で設定メニューを開いた状態）
  - `--select` キャラ選択画面から開始
  - `--shots=フォルダ` 60フレームごとにスクリーンショットを保存し、1800フレームで終了（`--headless` なしで実行する）
- 画面付きで実行するとゲームのウィンドウが一時的に表示される
- 技・システムを変えたら `tests/` のテストで確かめる。変更前（ライト版 `C:\1323` は1つ前の状態のことが多い）と出力を比べる回帰テストのやり方、テストを書くときの注意（実際のボタン入力で出す、発生は `s`+2 など）は `tests/README.md`

## exe の書き出し
- `export_presets.cfg` の "Windows Desktop"（x86_64、PCK を exe に埋め込み、リソース書き換えなし）
- コマンド: `--headless --path "C:\2D格ゲー" --export-release "Windows Desktop" "C:/2D格ゲー/export/SIGRUN_FIGHT.exe"`
- テンプレートは `%APPDATA%\Godot\export_templates\4.7.2.stable\`（デスクトップPC・ノートPCとも Windows x86_64 用のみ導入済み。ノートPCの Godot 4.5.1 では開かないこと）
- ユーザーのデスクトップのショートカットは `C:\1323\export\SIGRUN_FIGHT.exe` を開く（2026年末〜）。見た目や動きを変えて exe を作ったら、別名で残さず必ずこのファイルを置き換える（別名にしたため古い版が開かれ「直っていない」となった。2027-01-01）。起動中で置き換えられないときは閉じてもらう
- 実測: exe 104.3MB / zip 36.4MB、実行時メモリ約186MB。書き出した exe でも `-- --demo` などの起動オプションは使える

## Git の運用
- リモート: GitHub の非公開リポジトリ（`origin`）
- 作業前に `git pull`、作業後に commit → push。2台で同時に作業しない
- pull の前に Godot エディタを閉じる（古い内容で上書きされるのを防ぐ）
- `.godot/`（キャッシュ）と `export/`（書き出し）は同期しない
- **自動同期**: `.claude/settings.json` の Stop フックが、Claude の各ターン終了時に `.claude/hooks/auto-push.sh` を実行する。
  変更があれば「自動保存: 日時」でコミットして push する（変更がなければ何もしない）。
  push が拒否されたら `pull --rebase` して再 push。コンフリクトしたら rebase を中止してローカルにコミットを残し、メッセージで知らせる
- **変更するたびに毎回 GitHub に反映する（ユーザーの指示）**: ゲームやファイルを変更したら、その都度 commit → push する。
  変更をため込んでまとめて送らない。返答を書く前に push まで終わらせ、GitHub 側の HEAD と一致したことを確認する
- **反映完了の表示（ユーザーの指示）**: GitHub に反映した返答では、文章の一番最後に必ず次の1行を付ける:
  `✅ GitHub に反映完了（コミット xxxxxxx）`（xxxxxxx は push したコミットの短いハッシュ。複数あれば最新のもの）
  push できなかった場合は「反映完了」と書かず、`⚠️ GitHub への反映に失敗しました（理由）` と書く。ファイルを変えなかった返答には付けない
- **ライト版にも毎回反映する（ユーザーの指示・2026-12-04）**: `C:\1323` に軽量化した試作版（ライト版）がある（ノートPCのみ。GitHub には上げない・git 管理しない）。
  ゲームの変更を GitHub に反映したら、同じ変更をライト版にも入れる（`git show <コミット> --format= > パッチ` を `C:\1323` で
  `git apply --ignore-whitespace` するのが簡単。ライト版はキャラ描画キャッシュ等で行位置がずれているので、当たらない部分は手で合わせる）。
  入れたら `C:\1323\LITE_PROGRESS.md` の「本体からの取り込み」に1行追記し、ライト版でもエラー確認をする。起動中なら再起動する
- **ライト版の反映完了の表示**: GitHub の行の直前に `✅ ライト版（C:\1323）に反映完了` の1行を付ける。
  入れられなかったら `⚠️ ライト版への反映に失敗しました（理由）`。`C:\1323` がないPCでは `ℹ️ このPCにはライト版がないため未反映` と書く
- Stop フックの自動同期は、push し忘れたときの保険として残す。意味のある区切りでは、わかりやすいメッセージで先にコミットしてよい
- Godot エディタだけで編集した変更は自動では送られない（次に Claude が作業を終えたときに一緒に送られる）

## ユーザーとの進め方（2026-12-20 に別セッションへ引き継ぐためまとめた）
- 直接の依頼（「〜にしてください」）は実装し、自分で決めた部分（数値・演出など）とその理由を返答で説明する
- ゲームバランスに関わる相談（「どうなのかまだわからない」など）は、先にメリット・デメリットを示し、実装するかはユーザーが決める
- 数値や仕様が決まっていない依頼は、選択肢（おすすめ付き）で確認してから作る
- 試合中の表示（COUNTER、JUST GUARD、RESET STRIKE、PHANTOM STEP、TIME STOP など）はどの言語でも英語のまま。キャラ名も翻訳しない
- フレーム表記はストリートファイター式（押した瞬間が1F目）。返答では数値を実測して表で示すと伝わりやすい
- フレームデータの参考: スト6公式のフレーム表（streetfighter.com/6/ja-jp/character/<名前>/frame、アプリ内ブラウザで読める）、
  GitHub の FAT（D4RKONION/FAT の src/js/constants/framedata/）。supercombo.gg は取得を拒否される
- コミットメッセージは日本語で、最後に `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- ライト版を本体にまとめる案は、ユーザーが「今は検討する」と保留中（両方に反映を続ける）

## 2026-12-08 に出した改善候補の状況
- 済: カウンターヒット、4Fのジャンプ移行、受け身（その場・前転・後転）とハード/ソフトダウン、キー設定、CPUの強さ5段階、
  オプション画面、トレーニングの記録・再生・リバーサル・カウンター固定、エアリセット、SUB ゲージ技3種
- 未着手: パワーゲージの使い道を増やす（EX必殺技など）、2キャラの技の差別化（今は同じ技表）

## 進み具合
- 済: 基本対戦、必殺技・超必殺、CPU、2倍解像度の描き込み、距離に応じたズーム、ジャンプ追従カメラ、トレーニングモード、Git での管理
- 未確認: キーボードで手操作したときの入力履歴・トレーニング設定メニューの操作感

## 次にやること（候補）
- GitHub への push とノートPCでの clone
- Pixelorama で描いたドット絵への差し替えに対応
- キャラ追加、ステージ追加
- 投げ技、ダッシュ、ガードの細かい仕様
- 実行ファイル（.exe）への書き出し設定
