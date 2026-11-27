class_name LpcAnim
## Builds SpriteFrames from LPC sheets. Rows: 0 up, 1 left, 2 down, 3 right (or 1 row for hurt).
## Cells may be 64, 128 or 192 px — characters are centred in every cell, so all sizes line up.
## spec: {"fps": F, "loop": bool, "from": first_frame, "file": name}

static var _cache := {}

static func build(folder: String, anims: Dictionary, suffix: String = "") -> SpriteFrames:
	var key := folder + suffix + str(anims)
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for a in anims:
		var spec: Dictionary = anims[a]
		var path := "%s/%s%s.png" % [folder, spec.get("file", a), suffix]
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var rows := 1 if (a == "hurt" or spec.get("rows", 4) == 1) else 4
		var cell := tex.get_height() / rows
		var frames: int = spec.get("frames", tex.get_width() / cell)
		for d in 4:
			var n := "%s_%d" % [a, d]
			sf.add_animation(n)
			sf.set_animation_speed(n, spec["fps"])
			sf.set_animation_loop(n, spec.get("loop", false))
			var row := d if rows == 4 else 0
			for f in range(spec.get("from", 0), frames):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(f * cell, row * cell, cell, cell)
				sf.add_frame(n, at)
	_cache[key] = sf
	return sf
