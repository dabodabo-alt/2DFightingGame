# テスト用スクリプト

ゲームの動き（フレーム・入力・システム）を自動で確かめるための Godot スクリプトです。
このフォルダには `.gdignore` があるので、ゲーム本体（エディタ・書き出し）には含まれません。

## 実行のしかた

プロジェクトのフォルダ（`C:\2D格ゲー`）で、Godot のコンソール版を使って実行します。

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/test_ts.gd
```

- このPCの Godot（winget で入れたもの）:
  `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`
- 結果は `大文字の見出し: ...` の形で出ます（例 `TS neutral 5+HP+HK, ...`）。
  `grep -E '^[A-Z][A-Z0-9]+:? |SCRIPT ERROR'` で結果の行とエラーだけを取り出せます。
- 1本あたり数秒〜2分ほどかかります。重いので、同時に何本も動かさないでください。
- 終了時の `WARNING: ... ObjectDB instances were leaked` はエンジンのメッセージで、問題ありません。

### 変更前と変更後の比較（回帰テスト）

ライト版（`C:\1323`）は本体の1つ前の状態のことが多いので、比較の相手に使えます。
同じテストを両方で動かし、出力の差を見ます。

```
G=".../Godot_v4.7.2-stable_win64_console.exe"
run(){ (cd "$1"; timeout 170 "$G" --headless --path . -s "C:/2D格ゲー/tests/$2.gd" 2>&1 </dev/null | tr -d '\r' | grep -E '^[A-Z][A-Z0-9]+:? |SCRIPT ERROR' | grep -v '^WARNING'); }
diff <(run /c/1323 test_guard) <(run /c/2D格ゲー test_guard)
```

CPU の行動回数を数える行（`SRCPU`、`CPU vs fireball` など）は乱数で毎回変わるので、差が出ても問題ありません。

### スクリーンショット（shot_*.gd）

`shot_` で始まるものは画面を撮るので、`--headless` を付けずに（ウィンドウを出して）動かします。
ウィンドウが最小化されていると何も描かれません。画像は `tests/shots/` に保存されます（Git には入りません）。

## 一覧

| ファイル | 確かめること |
|---|---|
| test_frames / test_frames_mirror | 全通常技・必殺技の発生・ヒット/ガード時の有利不利（左右反転版も） |
| test_link / test_link_input / test_juggle | 目押しの猶予（実際のボタン入力で）、空中コンボ |
| test_priA | 4Fのジャンプ移行、カウンター、受け身・前転・後転、ロールキャッチ、記録 |
| test_priB | リバーサル、開始位置、ラウンド・時間の設定、キー設定、CPUレベル |
| test_sep | 最大距離の制限とカメラ |
| test_corner | 画面端の相手への前ジャンプで左右が入れ替わらないか（S＝そのまま、X＝入れ替わり、かっこ内は相手が動いた距離） |
| test_carry | ゲージの持ち越し（ラウンド間・トレーニング） |
| test_guard / test_jg / test_level / test_cross / test_crosscombo | ガード、ジャストガード、上中下段、めくり、めくり後のコンボ |
| test_jumpkick | ジャンプキックの届く距離、めくれるか、ジャンプ強K の絵の順番 |
| test_risewin / test_throwtech / test_airhit | 受け身の入力猶予、投げ抜け、空中ヒット（エアリセット） |
| test_subgauge / test_super2 / test_supergain | SUB ゲージ、Lv1 超必殺技、超必殺技のゲージ回収なし |
| test_subrev / test_srhold / test_srreach / test_srcpu | リセットストライク（フレーム・入力・リーチ・CPU） |
| test_qstep / test_qsframes | ファントムステップ（入力・無敵・すり抜け・1Fごとのフレーム） |
| test_ts | タイムストップ（入力・停止時間・キャンセル・ダメージ・投げ） |
| test_menu / shot_title | タイトルの階層メニュー（対戦／トレーニング／オプション）の行き先と戻り先。shot_title は4ページ×4言語（`title_<言語>_<ページ>.png`） |
| test_select | キャラ選択の手順（キャラ→カラー→ボタン確認）、戻る、同キャラの色かぶり防止、トレーニングのダミー |
| test_repeat / test_poll / test_revlabel | メニューの長押し、入力の読み取り、リバーサル表示 |
| test_rollback | 状態の保存と巻き戻し（毎フレーム8F戻してやり直しても試合が変わらないか、効果音が二重に鳴らないか、2P の入力が4F遅れて届く予測＋修正でも本来の試合になるか、保存・復元の時間とサイズ）。`-- pamuo` で PAMUO 入り、`only=0`〜`2` で1種類だけ |
| test_stale | 前の試合の値が次の試合の開始時に残らないか（残ると、オンライン対戦で誤って DESYNC と出る。left over が [] なら正常） |
| test_replay | リプレイ（VS 2P・VS CPU・デモ・一時停止ありの試合を記録→再生して全フレーム一致するか、残す数）。`-- pamuo` で PAMUO 入り |
| test_inputbits | 10ビット入力（全1024通りが以前の入力と同じになるか、実際のキーで） |
| test_determinism | 決定性（同じシードで2回動かして全フレーム一致するか、見た目用の乱数で試合がずれるか） |
| test_rematch | 試合後の再戦メニュー（再戦・キャラ選択・タイトル、VS CPU / VS 2P） |
| test_import | 旧名（SIGRUN BOUT、なければ DOT FIST）の設定・リプレイの引き継ぎ（初回だけコピー、上書きしない） |
| test_stage / shot_stage | ステージ選択の流れ・リプレイ・どのステージでも同じ試合結果になること／全ステージと選択画面の撮影（描画回数・準備時間も表示） |
| test_music | ステージごとの BGM（長さ・音量・ループ・切り替え）。`-- --wav` で tests/shots/ に書き出し |
| test_pamuo | PAMUO の全技の発生・有利・ダメージ、実際のコマンド、突進停止、リーチ、玉くぐり、めくり、キャンセル、永久コンボがないこと。`-- part=1`〜`4` に分けて同時に動かす |
| shot_pamuo | PAMUO の全技を8コマずつ（ウィンドウを出す。`-- part=0`〜`3`、`pamuo_<番号>.png`） |
| test_cpubalance | CPU 同士の勝敗と使った技の数（`-- c1=2 c2=0 games=10 seed=1`）。同じシードなら同じ結果なので、変更前後で REN・TORA の試合が変わっていないかの比較にも使える |
| test_pixel | ドット絵（全ポーズにコマがあるか、読み込みとコマ選びの時間、絵の切り替えで試合結果が変わらないか）。画面は shot_pixel。当たった瞬間の絵（全通常技）と歩きは shot_hit、歩く速さの測定と連続写真は shot_walk、玉を撃つ絵は shot_fireball、REN の対空技の風は shot_rise |
| test_vp | SubViewport への描き込み（画素を読むので、shot_* と同じく `--headless` なしで動かす） |
| shot_cmdlist | コマンド表の2ページを4言語で（`cmdlist_<言語>_<ページ>.png`） |
| shot_select | キャラクター選択画面（キャラ・カラー・ボタン確認・決定後・VS 2P） |
| shot_you | 自分の目印（体力バーの YOU と頭上の矢印）。モードごとにどちら側に付くかも調べる（全行 OK） |
| test_trmenu / shot_trmenu | トレーニング設定のページ分け（全ページの出入り・全項目の切り替え・Esc と○・4言語の文言。全行 OK）。shot_trmenu は5ページ×4言語（`trmenu_<言語>_<ページ>.png`） |
| shot_zoom | 選んでいる項目の文字のズーム（全メニュー × 日英、途中の動き `zoom_step_<フレーム>.png`）。大きさの変化がなめらかかも調べる（全行 OK） |
| shot_trhud | トレーニングの HUD（フレームメーター・ダメージ表示）の配置 |
| shot_* | 各機能の画面確認（言語別メニュー、受け身、リセットストライク、タイムストップなど） |

### オンライン対戦（2つ起動して自動で対戦させる）

同じPCで Godot を2つ起動し、片方が部屋を作り、もう片方がルームコードで入って自動操作で1試合します。
最後に両方が `NET RESULT` の行を出すので、試合結果・体力が同じで `desync at -1` なら成功です。

```
(timeout 100 "$G" --headless --path . -- --net-host --net-ip=203.0.113.45 --net-bot --net-quick > host.txt 2>&1 &); sleep 2
timeout 100 "$G" --headless --path . -- --net-join=J4YEF-K61F3 --net-bot > join.txt 2>&1
grep NET host.txt join.txt
```

- 上の例は、コードのアドレスには届かないので「同じネットワークで部屋を見つける」経路の確認になる
- コードのアドレスへ直接つなぐ経路は、`--net-ip` なしの部屋に `--net-join=127.0.0.1` で入る（ポート 47700 を別のプログラムで塞いでおくと、確実にこちらの経路になる）
- `--net-lag=4 --net-drop=0.1` を両方に付けると、通信の遅れ（4F）とパケットの消失（10%）があるときの巻き戻しを試せる
- `--net-rematch` を両方に付けると再戦して2試合
- 部屋のポートは1つなので、2組を同時に動かさない。timeout で止めた Godot は残ることがあるので、次のテストの前に確認する
- `--net-host --net-inet` は実際にルーターのポートを UPnP で開けるので、ユーザーの了承なしに自動テストで使わない
- ルームコードの往復は `test_roomcode.gd`、コード入力の画面は `test_roomentry.gd`、見た目は `shot_online.gd`

## テストを書くときの注意

- 技は必ず実際のボタン入力（`main.inputs = [...]` → `main._update_game()`）で出す。
  `fighter._start_move()` を直接呼ぶと押した瞬間のフレームが抜け、目押しが1F簡単に見える
  （2026-12-04 に `stun <= 0` と誤って直す原因になった。正しいのは `stun < 0`）。
- 発生はストリートファイター式（押した瞬間が1F目）で、`MOVES` の `s` ＋2。トレーニングのフレームメーターと同じ数え方。
- 「動けるようになるまでのフレーム」は、攻撃側より受けた側が1F遅れて読める。これは正常。
- `--quit-after N` は描画フレーム数。重いときは1描画で物理を何回も回すので、長い N は終わらないように見える。
  N は1200程度にして `timeout` を付ける。
- ベンチマークとスクリーンショットは、ウィンドウが最小化されていると描画されない。
- `Config.save_all` は呼ばない（実際の設定ファイルを上書きしてしまう）。

## フルスクリーンのテスト（test_fullscreen）

設定を書きこむので、`APPDATA` を `fstest` という名前の専用フォルダにして実行する（違うと何もせず終わる）。数秒だけ画面全体がゲームになる。

```bash
mkdir -p /tmp/fstest; APPDATA="$(cygpath -w /tmp/fstest)" "$G" --path . -s tests/test_fullscreen.gd
```
