extends SceneTree
## 모든 도트 그림을 한 장으로 모아 본다: -- <저장할 png 경로>
func _init() -> void:
	var out := Image.create_empty(400, 250, false, Image.FORMAT_RGBA8)
	out.fill(Color("7dab4e"))
	var x := 4
	var y := 4
	for id in Art.UNITS:
		for v in ["ally", "ally_step", "enemy"]:
			var im := Art.tex(id, v).get_image()
			if x + im.get_width() > 396:
				x = 4
				y += 26
			out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y + 24 - im.get_height()))
			x += im.get_width() + 3
	x = 4
	y += 28
	for id in Data.CARDS:
		if Data.CARDS[id].type in ["troop", "enchant", "tome"]: continue
		var im := Art.tex(id).get_image()
		if x + 40 > 396:
			x = 4
			y += 40
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		x += 40
	y += 42
	x = 4
	for id in Art.ICONS:
		var im := Art.tex(id).get_image()
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		x += 18
	out.resize(1600, 1000, Image.INTERPOLATE_NEAREST)
	out.save_png(OS.get_cmdline_user_args()[0])
	quit()
