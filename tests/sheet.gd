extends SceneTree
## 모든 도트 그림을 한 장으로 모아 본다: -- <저장할 폴더>
func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var out := Image.create_empty(640, 480, false, Image.FORMAT_RGBA8)
	out.fill(Color("6a9a50"))
	var x := 2
	var y := 2
	for id in Data.CARDS:
		if not Data.CARDS[id].type in ["base", "tower", "building"]: continue
		for l in [1, 2, 3]:
			var im := Art.tex(id, "ally", l).get_image()
			if x + 58 > 640:
				x = 2
				y += 68
			out.blend_rect(im, Rect2i(4, 6, 58, 80), Vector2i(x, y))
			x += 58
	_save(out, dir + "/buildings.png")
	out = Image.create_empty(480, 270, false, Image.FORMAT_RGBA8)
	out.fill(Color("6a9a50"))
	x = 4
	y = 4
	var ids := Art.UNITS.keys() + Art.SWAPS.keys().filter(func(i): return Art.is_unit(i)) + Art.ICONS.keys() + Art.SWAPS.keys().filter(func(i): return not Art.is_unit(i))
	for id in ids:
		var im := Art.tex(id).get_image()
		if x + im.get_width() > 476:
			x = 4
			y += 27
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y + 25 - im.get_height()))
		x += im.get_width() + 4
	_save(out, dir + "/units.png")
	quit()

func _save(im: Image, path: String) -> void:
	im.resize(im.get_width() * 3, im.get_height() * 3, Image.INTERPOLATE_NEAREST)
	im.save_png(path)
