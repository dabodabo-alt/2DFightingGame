extends SceneTree
# 部屋コード: IP とポート → コード → IP とポートに戻るか。打ち間違い（1文字違い）を見抜けるか。IP 直接入力も読めるか
const Netplay = preload("res://scripts/netplay.gd")
func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := 0
	var caught := 0
	var typos := 0
	for i in 5000:
		var ip := "%d.%d.%d.%d" % [rng.randi_range(0, 255), rng.randi_range(0, 255), rng.randi_range(0, 255), rng.randi_range(0, 255)]
		var port := rng.randi_range(1, 65535) if i % 2 == 0 else Netplay.GAME_PORT
		var code := Netplay.make_code(ip, port)
		var d := Netplay.parse_code(code)
		if d.get("ip", "") != ip or int(d.get("port", 0)) != port or code.length() != 11:
			bad += 1
		# 1文字だけ変える
		var k := rng.randi_range(0, 10)
		if k == 5:
			continue
		var ch := Netplay.CODE_CHARS[rng.randi_range(0, 31)]
		if ch == code[k]:
			continue
		var t := code.substr(0, k) + ch + code.substr(k + 1)
		typos += 1
		if Netplay.parse_code(t).is_empty():
			caught += 1
	print("ROOMCODE roundtrip: 5000 codes, bad %d" % bad)
	print("ROOMCODE one-letter typos caught: %d / %d" % [caught, typos])
	print("ROOMCODE sample: 203.0.113.45 -> %s" % Netplay.make_code("203.0.113.45"))
	print("ROOMCODE lower case / no dash / O for 0: %s" % str(Netplay.parse_code(Netplay.make_code("203.0.113.45").to_lower().replace("-", "").replace("0", "o"))))
	print("ROOMCODE plain address: %s / %s / bad %s" % [Netplay.parse_code("192.168.1.5"), Netplay.parse_code(" 1.2.3.4:5000 "), Netplay.parse_code("1.2.3.999")])
	print("ROOMCODE shared address: 100.64.1.1 %s, 192.168.1.1 %s, 8.8.8.8 %s" % [Netplay.is_shared_address("100.64.1.1"), Netplay.is_shared_address("192.168.1.1"), Netplay.is_shared_address("8.8.8.8")])
	quit()
