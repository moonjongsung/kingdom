class_name Art
extends RefCounted
## 모든 도트 그림을 코드로 찍어 낸다. 그림 파일이 없으므로 글자 격자를 고치면 그림이 바뀐다.
## 원칙: 그림 1픽셀 = 화면 1픽셀, 윤곽선과 명암은 자동으로 입힌다.

const PAL := {
	"k": Color("1a1423"), "s": Color("d5dee6"), "S": Color("93a3b8"), "D": Color("566080"),
	"f": Color("f2c79c"), "F": Color("cc8f6a"), "b": Color("4a7ede"), "B": Color("2b4a99"),
	"r": Color("dc4a4a"), "R": Color("8f2a48"), "o": Color("f08a34"), "y": Color("ffd75e"),
	"g": Color("6cbf52"), "G": Color("357a48"), "w": Color("f4eedb"), "W": Color("c2b59c"),
	"n": Color("9c6440"), "N": Color("5e3a30"), "p": Color("a568d8"), "P": Color("5f3789"),
	"c": Color("7ae6dc"), "C": Color("3a9aa8"), "e": Color("e8486a"),
}
const OUTLINE_ALLY := Color("1a1423")
const OUTLINE_ENEMY := Color("7a1230")

const UNITS := {
	"swordsman": [
		"...rr.......",
		"..sSSS....s.",
		".sSSSSS...s.",
		".SSkfkf...s.",
		".SSffff...s.",
		"..SffF...yyy",
		".bbbbbb...n.",
		"DSbbybbffff.",
		"DSbbybbF....",
		"DSbbbbB.....",
		"..NnnnN.....",
		"..DD..DD....",
		"..NN..NN...."],
	"archer": [
		"...ggg......",
		"..ggggg..n..",
		".gggffg...n.",
		".ggfkfk..wn.",
		".Ggffff.w.n.",
		"..GffF.w..n.",
		".ngggg.ssssy",
		".nggggffw.n.",
		".nGgggF..wn.",
		"..Ggggg...n.",
		"..NnnnN..n..",
		"..nn..nn....",
		"..NN..NN...."],
	"skeleton": [
		"............",
		"..wwwww.....",
		".wwwwwww..s.",
		".wkkwkkw..s.",
		".wkkwkkw.s..",
		"..wwkww..s..",
		"..wkwkw.s...",
		"....W...ny..",
		"..wwwwwwn...",
		"....W.......",
		"..wwwww.....",
		"..w...w.....",
		"..W...W.....",
		".WW..WW....."],
	"necromancer": [
		"....pp...cc.",
		"..pppp..cwc.",
		".pppppp..cc.",
		".pPkkkkp.n..",
		".pPckkcp.n..",
		".pPkkkkp.n..",
		"..pPPPp..n..",
		".pppppppwn..",
		".pppyppPwn..",
		".pppypp..n..",
		".pppyppp.n..",
		".PpppppP.n..",
		"PPPPPPPPP..."],
	"mushroom": [
		"...rrrrr....",
		".rrwrrrrrr..",
		"rwwrrrwwrrr.",
		"rrrrwrwwrrR.",
		"RrrrrrrrrRR.",
		".RRRRRRRRR..",
		"...wwwwww...",
		"..wwkwwkw...",
		"..wwkwwkw.n.",
		"..wwwwwwwwn.",
		"..WwwwwwW.n.",
		"..WWwwwWW...",
		"...NN.NN...."],
	"wolf": [
		"..............",
		"...........D.D",
		"..........SDSD",
		"S........SSSSS",
		"SS......SSSkSS",
		".SS.SSSSSSSSSk",
		".SSSSSSSSSSsww",
		"..SSSSSSSSss..",
		"..DSSSSSSss...",
		"..DSSDDSSS....",
		"..DD.D..SD....",
		"..D..D..S.D...",
		".DD.DD.SS.DD.."],
	"imp": [
		".y......y...",
		".yr....ry...",
		"..rrrrrr....",
		"..rykryk..oo",
		"R.rykryk.oyo",
		"RRrrrrrr..oo",
		"RR.rwwr..r..",
		"R.RrrrrrRr..",
		"...rrrr.....",
		"...Rrrr.....",
		"...r..r..r..",
		"..RR.RR..r..",
		"........rr.."],
	"bomber": [
		".......yo...",
		"......n.y...",
		"....DDDD....",
		"..DDDDDDDD..",
		".DDsDDDDDDk.",
		".DssDDDDDDk.",
		".DDDwkDwkDk.",
		".DDDwkDwkDk.",
		".DDDDDDDDkk.",
		"..DDDoooDk..",
		"...kkkkkk...",
		"...oo..oo...",
		"..ooo.ooo..."],
	"king_steel": [
		".....y..y..y.........",
		".....yyyyyyy.........",
		".....yryyyry......s..",
		"....sSSSSSSSs....sss.",
		"....SSSSSSSSS....sSs.",
		"....SSkfffkfS....sSs.",
		"....SSkfffkfS....sSs.",
		"....SSfffffff....sSs.",
		"....SnnfffnnS....sSs.",
		"..SSSnnnnnnnSSS..sSs.",
		".sSSSSnnnnnSSSSs.sSs.",
		".sSSSbbnnnbbSSSs.sSs.",
		".SSSbbbbybbbbSSSyyyyy",
		".rSSbbbyyybbbSSfff...",
		".rrSbbbbybbbbS.fffn..",
		".rrSbbbbbbbbbS...n...",
		".rrDDDDDDDDDDD...n...",
		".rrSbbbbbbbbbS.......",
		".rRSSBBBBBBBSS.......",
		".RR.SSSS.SSSS........",
		"....DDDD.DDDD........",
		"...DDDDD.DDDDD......."],
	"king_bone": [
		".....p...p...p.......",
		".....pp.ppp.pp...cc..",
		".....pppycyppp..cwwc.",
		"....wwwwwwwwww..cwwc.",
		"...PwwwwwwwwwwP..cc..",
		"...PwkkkwwkkkwP..yy..",
		"...PwkckwwkckwP...n..",
		"...PwkkkwwkkkwP...n..",
		"...PPwwwkkwwwPP...n..",
		"...PPwkwkwkwwPP...n..",
		"...PPPwwwwwwPPP...n..",
		"..PPppppwwppppPP..n..",
		".PPpppppyyppppppwwn..",
		".PPppppyccypppppwwn..",
		".PPppPppyyppPpp...n..",
		"..PppPppppppPpp...n..",
		"..PppPppppppPpp...n..",
		"..PpppPppppPppp...n..",
		".PPpppPppppPpppP..n..",
		".PpppppPppPppppP..n..",
		"PPPppppPppPppppPP....",
		"PPPPPPPPPPPPPPPPP...."],
	"king_forest": [
		".n..n.........n..n...",
		".nn.n.........n.nn...",
		"..nnnn.......nnnn....",
		"....nn.ggggg.nn......",
		".....ngggrgggn.......",
		"....gggggggggrg......",
		"....grnnnnnnngg......",
		"....gnnnnnnnnng......",
		"....gnykkykknng...g..",
		"....gnykkykknng..ggg.",
		"....ggnnnnnnngg.ggrg.",
		".....gggnnnggg...gn..",
		"...ggggggggggggg..n..",
		"..ggggGgggggGgggg.n..",
		".gnggGGggggGGggnnnn..",
		".nn.gGGgyygGGg.nnn...",
		".nn.ggGgyygGgg....n..",
		".NN.nggggggggn....n..",
		"....nnggggggnn....n..",
		"....nnn.gg.nnn....n..",
		"....NNN....NNN.......",
		"...NNNNN..NNNNN......"],
	"king_fire": [
		"......o...y..........",
		"..w...oo.oy...w......",
		"..ww..yooyoo.ww......",
		"..wW.oyyyyyo.Ww......",
		"...WWrryyyrrWW.......",
		"....WrrrrrrrW....o...",
		"....rrrrrrrrr...oo...",
		"....rykrrrykr...oyo..",
		"....rykrrrykr..ooyo..",
		"....rrrrrrrrr..oyyo..",
		"....rwRRRRRwr...yy...",
		".RR.rrwRRRwrr...DD...",
		".RRRrrrrrrrrrR..n....",
		".RRrrryyyyyrrrrrn....",
		".RrrrrryoyrrrRrrn....",
		".RrrRrrroorrrR..n....",
		"..rrRrrrrrrrr...n....",
		"..oo.rrrrrrrr...n....",
		".....RRrrrrRR...n....",
		".....rrr..rrr........",
		".....RRR..RRR........",
		"....kkRR.kkRR........"],
}

const ICONS := {
	"armor": [
		"SS........SS",
		"SSSS....SSSS",
		"sSSSSSSSSSSD",
		"sSSSyyyySSSD",
		"sSSyyooyySSD",
		".sSSyyyySSD.",
		".sSSSyySSSD.",
		".sSSSSSSSSD.",
		".sSSSSSSSSD.",
		"..SDDDDDDS..",
		"..sSSSSSSD..",
		"..SSD..SSD.."],
	"bloodpact": [
		".....rr.....",
		".....rr.....",
		"....rrrr....",
		"....rwrr....",
		"...rrwrrr...",
		"...rwrrrr...",
		"..rrwrrrrr..",
		"..rwwrrrrr..",
		"..rwrrrrrR..",
		"..rrrrrrRR..",
		"...rrrrRR...",
		"....RRRR...."],
	"venom": [
		".gg......gg.",
		".gwg....gwg.",
		".gwwg..gwwg.",
		"..wwg..gww..",
		"..www..www..",
		"..wwW..wwW..",
		"...wW...wW..",
		"...wW...wW..",
		"...w....w...",
		"...g....g...",
		"..ggg...g...",
		"..ggg......."],
	"ember": [
		".....o......",
		"....oo...o..",
		"..o.ooo.oo..",
		"..oooyoooo..",
		".oooyyyooo..",
		".ooyyyyyoor.",
		".ooyywwyyor.",
		".ooyywwyyor.",
		".rooyywyyor.",
		"..rooyyyor..",
		"...rrooorr..",
		".....rrr...."],
	"promotion": [
		".....yy.....",
		"....yyyy....",
		"...yyyyyy...",
		"..yyy..yyy..",
		".yyy....yyy.",
		"......y.....",
		".....yy.....",
		"....yyyy....",
		"...yyyyyy...",
		"..yyy..yyy..",
		".yyy....yyy.",
		".oo......oo."],
	"sacrifice": [
		"..........ss",
		".........ssS",
		"........ssS.",
		".......ssS..",
		"......ssS...",
		".....ssS....",
		".y..ssS.....",
		".yyssS......",
		"..yyS.......",
		".rnyyy......",
		".rr...r.....",
		"rrrr.rrr...."],
	"harvest": [
		"..y..y..y...",
		".yyy.y.yyy..",
		"..yyyyyyy...",
		".yyyyyyyyy..",
		"..oyyyyyo...",
		"...yyyyy....",
		"..rrrrrrr...",
		"..rrryrrr...",
		"...oyyyo....",
		"..oyyoyyo...",
		"..oy.o.yo...",
		".oo..o..oo.."],
	"meteor": [
		"yy..o.......",
		".yyo.oo.....",
		"o.yyoooo....",
		".ooyyooo....",
		"..ooyyrrrr..",
		".oooorrNNrr.",
		"...oorNnnNr.",
		"...oorNnNNNr",
		"....orNNnnNr",
		".....rNNnnNr",
		"......rNNNr.",
		".......rrr.."],
	"heart": [
		".rr.rr.",
		"rwrrrrr",
		"rrrrrrr",
		"rrrrrrR",
		".rrrrR.",
		"..rrR..",
		"...R..."],
	"coin": [
		"..yyy..",
		".ywyyo.",
		".wyoyo.",
		".yyoyo.",
		".yyoyo.",
		".yyyoo.",
		"..ooo.."],
	"skull": [
		".wwwww.",
		"wwwwwww",
		"wkkwkkw",
		"wkkwkkw",
		".wwkww.",
		".wkwkw."],
	"sword": [
		".....ss",
		"....ssS",
		"...ssS.",
		"n.ssS..",
		".nnS...",
		".nn....",
		"n..n..."],
	"scroll": [
		"WwwwwwW",
		".wNNNw.",
		".wwwww.",
		".wNNNw.",
		".wwwww.",
		"WwwwwwW"],
	"bag": [
		"..nnn..",
		"...y...",
		"..nnn..",
		".nnynn.",
		".nyyyn.",
		".nnynN.",
		"..NNN.."],
	"flag": [
		"nggg...",
		"nggggg.",
		"nggggg.",
		"nggg...",
		"n......",
		"n......",
		"n......"],
}

static var cache := {}

static func tex(id: String, variant: String = "ally") -> Texture2D:
	var key := id + ":" + variant
	if cache.has(key): return cache[key]
	var img: Image
	if UNITS.has(id):
		img = _from_rows(UNITS[id])
		if variant == "ally_step" or variant == "enemy_step": img = _step(img)
		_shade(img)
		if variant == "ally_portrait": pass
		elif variant.begins_with("enemy") or variant == "flash_enemy": img.flip_x()
		img = _outline(img, OUTLINE_ENEMY if variant.begins_with("enemy") else OUTLINE_ALLY)
	elif ICONS.has(id):
		img = _from_rows(ICONS[id])
		img = _outline(img, OUTLINE_ALLY)
	else:
		img = _outline(Buildings.paint(id), OUTLINE_ALLY)
	if variant.begins_with("flash"):
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0: img.set_pixel(x, y, Color.WHITE)
	cache[key] = ImageTexture.create_from_image(img)
	return cache[key]

static func _from_rows(rows: Array) -> Image:
	var w := 0
	for r: String in rows: w = maxi(w, r.length())
	var img := Image.create_empty(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var r: String = rows[y]
		for x in r.length():
			if PAL.has(r[x]): img.set_pixel(x, y, PAL[r[x]])
	return img

## 걷는 두 번째 프레임: 발 두 줄을 안쪽으로 모으고 몸을 1픽셀 내린다.
static func _step(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(0, 0, w, h - 2), Vector2i(0, 1))
	for x in w:
		var c := src.get_pixel(x, h - 1)
		if c.a > 0:
			var nx := clampi(x + (1 if x < w / 2 - 1 else -1), 0, w - 1)
			img.set_pixel(nx, h - 1, c)
	return img

## 위에서 오는 빛: 맨 위 가장자리는 밝게, 맨 아래 가장자리는 어둡게.
static func _shade(img: Image) -> void:
	var src: Image = img.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a == 0 or c.v < 0.2: continue
			var up := y == 0 or src.get_pixel(x, y - 1).a == 0
			var left := x == 0 or src.get_pixel(x - 1, y).a == 0
			var down := y < h - 1 and src.get_pixel(x, y + 1).a == 0
			if up and not down: img.set_pixel(x, y, c.lerp(Color("fff6d8"), 0.28))
			elif down or (left and y > h / 2): img.set_pixel(x, y, c.lerp(Color("2a1c48"), 0.28))

static func _outline(src: Image, color: Color) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create_empty(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h + 2:
		for x in w + 2:
			var sx := x - 1
			var sy := y - 1
			if sx >= 0 and sy >= 0 and sx < w and sy < h and src.get_pixel(sx, sy).a > 0:
				img.set_pixel(x, y, src.get_pixel(sx, sy))
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p := Vector2i(sx, sy) + d
				if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and src.get_pixelv(p).a > 0:
					img.set_pixel(x, y, color)
					break
	return img
