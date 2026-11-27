extends Node2D
## Builds and runs one story chapter: environment, enemies, mission objectives, boss,
## story cards, save on completion, and the hand-off to the next chapter.

const TILE := 32

const GROUND := preload("res://assets/world/ground.png")
const CAMPFIRE := preload("res://assets/world/campfire_sheet.png")
const MUSHROOMS := preload("res://assets/world/mushrooms_sheet.png")
const FLOWERS := preload("res://assets/world/wildflowers_sheet.png")

const PlayerScript := preload("res://scripts/player.gd")
const GruntScript := preload("res://scripts/grunt.gd")
const BossScript := preload("res://scripts/boss.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const BreakableScript := preload("res://scripts/breakable.gd")
const ChestScript := preload("res://scripts/chest.gd")
const ObjectiveScript := preload("res://scripts/objective.gd")
const HudScript := preload("res://scripts/hud.gd")
const StoryScript := preload("res://scripts/story.gd")
const PauseScript := preload("res://scripts/pause.gd")
const TouchScript := preload("res://scripts/touch.gd")

const OAKS := ["oak1", "oak2", "oak3", "oak4", "oak5", "oak6", "oak7", "oak8"]
const PINES := ["pine1", "pine2", "pine3", "pine4"]

var cfg: Dictionary
var W := 60
var H := 44
var WORLD := Vector2.ZERO
var world: Node2D
var ground: TileMapLayer
var sid := 0
var player: Actor
var hud: CanvasLayer
var spawn := Vector2.ZERO
var boss_pos := Vector2.ZERO
var boss: Enemy
var occupied: Array = []            # [center, radius] no-build zones
var trees: Array = []
var noise := FastNoiseLite.new()
var tex_cache := {}
var progress := 0
var objective_done := false
var finished := false

func _ready() -> void:
	randomize()
	cfg = Chapters.LIST[Game.chapter]
	noise.seed = randi()
	noise.frequency = 0.0045
	WORLD = Vector2(W * TILE, H * TILE)
	_make_ground_layer()
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_build_bounds()
	match cfg["theme"]:
		"farm": _build_farm()
		"forest": _build_forest()
		"town": _build_town()
		"beach": _build_beach()
		"ship": _build_ship()
	_spawn_player()
	_spawn_enemies()
	_atmosphere()

	hud = HudScript.new()
	add_child(hud)
	hud.bind_player(player)
	_update_objective()
	add_child(PauseScript.new())
	if Game.touch_mode:
		add_child(TouchScript.new())
	Game.play_music("res://assets/music/%s.ogg" % ("theme_plain" if cfg["theme"] in ["farm", "beach"] else "theme_lost_village"), -10.0)

	var story := StoryScript.new()
	story.setup(cfg["title"], cfg["intro"], "Begin")
	add_child(story)

# ================================================================ ground helpers

func _make_ground_layer() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = GROUND
	src.texture_region_size = Vector2i(TILE, TILE)
	for y in 6:
		for x in 8:
			src.create_tile(Vector2i(x, y))
	sid = ts.add_source(src)
	ground = TileMapLayer.new()
	ground.tile_set = ts
	ground.z_index = -20
	add_child(ground)

func _cell(x: int, y: int, c: Vector2i) -> void:
	ground.set_cell(Vector2i(x, y), sid, c)

func _fill(rect: Rect2i, picks: Array) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			_cell(x, y, picks[0] if randf() < 0.6 else picks.pick_random())

const GRASS := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0)]
const DIRT := [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1)]
const SAND := [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]
const WATER := [Vector2i(0, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)]
const DEEP := [Vector2i(2, 3)]
const STONE := [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)]
const PLANKS := [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]
const PLANKS_LIGHT := [Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)]

func _dirt_patch(c: Vector2i) -> void:
	for dx in 2:
		for dy in 2:
			_cell(c.x + dx, c.y + dy, Vector2i(dx, 1 + dy))

func _tex(name: String) -> Texture2D:
	if not tex_cache.has(name):
		tex_cache[name] = load("res://assets/world/%s.png" % name)
	return tex_cache[name]

func _free(p: Vector2, pad: float = 0.0) -> bool:
	for z in occupied:
		if p.distance_to(z[0]) < z[1] + pad:
			return false
	return true

func _reserve(p: Vector2, r: float) -> void:
	occupied.append([p, r])

func _rand_point(margin: float = 80.0) -> Vector2:
	return Vector2(randf_range(margin, WORLD.x - margin), randf_range(margin, WORLD.y - margin))

## Solid object whose base sits at pos.
func _prop(tex: Texture2D, pos: Vector2, foot: Vector2, base_y: float, region: Rect2 = Rect2(), tint: Color = Color.WHITE) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = pos
	var s := Sprite2D.new()
	if region.size != Vector2.ZERO:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = region
		s.texture = a
	else:
		s.texture = tex
	s.centered = false
	s.modulate = tint
	s.position = Vector2(-s.texture.get_width() / 2.0, -base_y)
	body.add_child(s)
	if foot != Vector2.ZERO:
		var shape := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = foot
		shape.shape = r
		shape.position = Vector2(0, -foot.y / 2.0)
		body.add_child(shape)
	world.add_child(body)
	return body

func _decor(tex: Texture2D, pos: Vector2, region: Rect2 = Rect2(), flat: bool = false) -> void:
	var s := Sprite2D.new()
	if region.size != Vector2.ZERO:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = region
		s.texture = a
	else:
		s.texture = tex
	s.centered = false
	if flat:
		s.position = pos - s.texture.get_size() / 2.0
		s.z_index = -12
		add_child(s)
	else:
		var holder := Node2D.new()
		holder.position = pos
		s.position = -Vector2(s.texture.get_width() / 2.0, s.texture.get_height() - 2)
		holder.add_child(s)
		world.add_child(holder)

func _tree(kind: String, pos: Vector2) -> void:
	var tex := _tex(kind)
	var body := _prop(tex, pos, Vector2(18, 10), tex.get_height() - 4)
	trees.append([body, body.get_child(0)])

func _plants(n: int, list: Array, avoid_pad: float = 0.0) -> void:
	for i in n:
		var p := _rand_point(40)
		if avoid_pad > 0.0 and not _free(p, avoid_pad):
			continue
		_decor(_tex(list.pick_random()), p)

func _flowers(n: int) -> void:
	for i in n:
		_decor(FLOWERS, _rand_point(30), Rect2((randi() % 9) * 16, (randi() % 10) * 16, 16, 16), true)

func _mushrooms(n: int, near: Vector2 = Vector2.INF, r: float = 0.0) -> void:
	for i in n:
		var p := _rand_point(30) if near == Vector2.INF else near + Vector2.from_angle(randf() * TAU) * randf_range(20, r)
		_decor(MUSHROOMS, p, Rect2((randi() % 6) * 32, (randi() % 4) * 32, 32, 32))

func _forest_fill(density_bias: float, kinds: Array, pad: float = 18.0) -> void:
	for x in range(0, int(WORLD.x) + 54, 54):
		for y in range(0, int(WORLD.y) + 44, 44):
			var p := Vector2(x + randf_range(-16, 16), y + randf_range(-14, 14))
			var edge: float = minf(minf(p.x, WORLD.x - p.x), minf(p.y, WORLD.y - p.y))
			var dens := noise.get_noise_2d(p.x, p.y) + density_bias + (0.9 if edge < 80.0 else 0.0)
			if dens < -0.15 or randf() > 0.42 + dens:
				continue
			if edge >= 80.0 and not _free(p, pad):
				continue
			_tree(kinds.pick_random(), p)

func _rocks(n: int) -> void:
	for i in n:
		var p := _rand_point(60)
		if not _free(p, 10.0):
			continue
		match randi() % 4:
			0: _prop(_tex("rock_big"), p, Vector2(44, 16), 60)
			1: _prop(_tex("rock_big2"), p, Vector2(44, 16), 60)
			2: _prop(_tex("rock_med"), p, Vector2(40, 12), 30)
			3: _prop(_tex("stump"), p, Vector2(20, 10), 40)

func _campfire(c: Vector2, big: bool = false) -> void:
	var holder := Node2D.new()
	holder.position = c
	var fire := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", 9)
	for i in 4:
		var a := AtlasTexture.new()
		a.atlas = CAMPFIRE
		a.region = Rect2(i * 32, 32, 32, 32)
		sf.add_frame("default", a)
	fire.sprite_frames = sf
	fire.offset = Vector2(0, -12)
	if big:
		fire.scale = Vector2(1.6, 1.6)
	fire.play()
	fire.frame = randi() % 4
	holder.add_child(fire)
	var light := PointLight2D.new()
	light.texture = Game.glow_tex
	light.texture_scale = 7.0 if big else 5.0
	light.color = Color(1.0, 0.6, 0.25)
	light.energy = 1.1
	light.position = Vector2(0, -10)
	holder.add_child(light)
	var tw := light.create_tween().set_loops()
	tw.tween_property(light, "energy", 0.8, 0.17)
	tw.tween_property(light, "energy", 1.2, 0.21)
	world.add_child(holder)

func _lamp(p: Vector2) -> void:
	var b := _prop(_tex("lamp"), p, Vector2(8, 6), 92)
	var light := PointLight2D.new()
	light.texture = Game.glow_tex
	light.texture_scale = 3.2
	light.color = Color(1.0, 0.8, 0.5)
	light.energy = 0.5
	light.position = Vector2(0, -70)
	b.add_child(light)

func _crates(c: Vector2, n: int, spread: float = 60.0) -> void:
	for k in n:
		var p := c + Vector2.from_angle(randf() * TAU) * randf_range(spread * 0.5, spread)
		var b := BreakableScript.new()
		b.setup("crate" if randf() < 0.5 else "barrel")
		b.position = p
		world.add_child(b)

func _chest(p: Vector2, items: Array) -> void:
	var c := ChestScript.new()
	c.setup(items)
	c.position = p
	world.add_child(c)
	_reserve(p, 30)

func _objective(kind: String, p: Vector2) -> void:
	var o := ObjectiveScript.new()
	o.setup(kind)
	o.position = p
	world.add_child(o)
	_reserve(p, 60)

func _wall_rect(r: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.position + r.size / 2.0
	body.add_child(shape)
	add_child(body)

func _build_bounds() -> void:
	_wall_rect(Rect2(-40, -40, WORLD.x + 80, 50))
	_wall_rect(Rect2(-40, WORLD.y - 10, WORLD.x + 80, 50))
	_wall_rect(Rect2(-40, -40, 50, WORLD.y + 80))
	_wall_rect(Rect2(WORLD.x - 10, -40, 50, WORLD.y + 80))

# ================================================================ environments

func _build_farm() -> void:
	_fill(Rect2i(0, 0, W, H), GRASS)
	spawn = Vector2(WORLD.x * 0.5, WORLD.y - 230)
	boss_pos = Vector2(WORLD.x * 0.5, 230)
	_reserve(spawn, 120)
	_reserve(boss_pos, 150)
	# farmhouse, barn and yard
	_prop(_tex("house_c"), Vector2(WORLD.x * 0.5 - 300, 260), Vector2(150, 70), 156)
	_reserve(Vector2(WORLD.x * 0.5 - 300, 220), 110)
	_prop(_tex("house_b"), Vector2(WORLD.x * 0.5 + 290, 250), Vector2(170, 80), 186)
	_reserve(Vector2(WORLD.x * 0.5 + 290, 200), 120)
	for i in 7:
		var p := Vector2(WORLD.x * 0.5 + randf_range(-200, 200), 320 + randf_range(-30, 30))
		_dirt_patch(Vector2i(int(p.x / TILE), int(p.y / TILE)))
	# crop fields with fences
	for f in 6:
		var c := Vector2(260 + (f % 3) * 620, 640 + int(f / 3) * 420) + Vector2(randf_range(-40, 40), randf_range(-30, 30))
		if c.distance_to(spawn) < 200:
			continue
		for gx in 3:
			for gy in 2:
				_decor(_tex("field"), c + Vector2(gx * 96 - 96, gy * 96 - 48), Rect2(), true)
				if randf() < 0.75:
					for k in 3:
						_decor(_tex(["tallgrass", "tallgrass2", "leafy2"].pick_random()), c + Vector2(gx * 96 - 96 + randf_range(-30, 30), gy * 96 - 48 + randf_range(-20, 30)))
		for k in 3:
			_prop(_tex("fence_h"), c + Vector2(k * 96 - 96, -110), Vector2(96, 10), 30)
		if randf() < 0.6:
			_campfire(c + Vector2(randf_range(-60, 60), randf_range(-20, 40)), true)   # burning field
		_reserve(c, 150)
	for i in 14:
		var p := _rand_point(100)
		if _free(p, 30):
			_prop(_tex("hay"), p, Vector2(40, 16), 50)
	_chest(Vector2(WORLD.x * 0.5 - 220, 360), ["potion_fire", "potion_heal", "coin", "coin"])
	_chest(_rand_point(150), ["potion_frost", "coin", "coin"])
	_crates(Vector2(WORLD.x * 0.5 + 200, 380), 4)
	_forest_fill(-0.62, OAKS, 40.0)
	_plants(140, ["bush1", "bush2", "leafy1", "tallgrass", "tallgrass2"], 30)
	_flowers(160)
	_rocks(14)

func _build_forest() -> void:
	_fill(Rect2i(0, 0, W, H), GRASS)
	spawn = Vector2(170, WORLD.y - 170)
	boss_pos = Vector2(WORLD.x - 300, 280)
	_reserve(spawn, 140)
	_reserve(boss_pos, 240)
	# trail
	var trail: Array = []
	for i in 15:
		var t := i / 14.0
		var p := spawn.lerp(boss_pos, t) + (boss_pos - spawn).orthogonal().normalized() * sin(t * PI * 2.5) * 160.0 * (1.0 - absf(t - 0.5))
		trail.append(p)
		_reserve(p, 58)
		if i % 2 == 0:
			_dirt_patch(Vector2i(int(p.x / TILE), int(p.y / TILE)))
	# moonstones in clearings off the trail
	for i in 3:
		var p: Vector2 = trail[3 + i * 4] + Vector2.from_angle(randf() * TAU) * randf_range(160, 240)
		p = p.clamp(Vector2(150, 150), WORLD - Vector2(150, 150))
		_reserve(p, 110)
		_objective("shrine", p)
		_mushrooms(10, p, 90)
		_crates(p, 2, 80)
	for i in 3:
		_chest(_rand_point(200), [Game.SPELL_ORDER.pick_random(), Game.SPELL_ORDER.pick_random(), "coin", "coin"])
	for i in 18:
		var a := TAU * i / 18.0
		var p := boss_pos + Vector2(cos(a) * 250, sin(a) * 200)
		if _free(p, -60):
			_tree("dead" if i % 2 else PINES.pick_random(), p)
	_forest_fill(0.05, OAKS + OAKS + PINES)
	_plants(320, ["bush1", "bush2", "bush3", "leafy1", "leafy2", "leafy3", "fern", "bigfern", "tallgrass", "cypress"], 20)
	_flowers(200)
	_mushrooms(80)
	_rocks(30)

func _build_town() -> void:
	_fill(Rect2i(0, 0, W, H), GRASS)
	# streets: a grid of stone roads
	var roads_x := [int(W * 0.25), int(W * 0.5), int(W * 0.75)]
	var roads_y := [int(H * 0.3), int(H * 0.68)]
	for rx in roads_x:
		_fill(Rect2i(rx - 2, 0, 4, H), STONE)
	for ry in roads_y:
		_fill(Rect2i(0, ry - 2, W, 4), STONE)
	var plaza := Vector2(roads_x[1] * TILE, (roads_y[0] + roads_y[1]) / 2.0 * TILE)
	_fill(Rect2i(roads_x[1] - 7, roads_y[0], 14, roads_y[1] - roads_y[0]), STONE)
	spawn = Vector2(roads_x[0] * TILE, WORLD.y - 100)
	boss_pos = plaza + Vector2(0, -60)
	_reserve(spawn, 110)
	_reserve(plaza, 230)
	for rx in roads_x:
		_reserve_line(Vector2(rx * TILE, 0), Vector2(rx * TILE, WORLD.y), 70)
	for ry in roads_y:
		_reserve_line(Vector2(0, ry * TILE), Vector2(WORLD.x, ry * TILE), 70)
	_prop(_tex("fountain"), plaza + Vector2(0, 30), Vector2(56, 26), 90)
	for i in 8:
		var a := TAU * i / 8.0
		_lamp(plaza + Vector2(cos(a) * 190, sin(a) * 110))
	for rx in roads_x:
		for y in range(120, int(WORLD.y), 300):
			_lamp(Vector2(rx * TILE + 80, y))
	# houses fill the blocks between roads
	var houses := ["house_a", "house_b", "house_c"]
	var feet := {"house_a": Vector2(230, 90), "house_b": Vector2(170, 80), "house_c": Vector2(150, 70)}
	var tries := 0
	var placed := 0
	while placed < 16 and tries < 400:
		tries += 1
		var h: String = houses.pick_random()
		var p := _rand_point(140)
		var tex := _tex(h)
		if not _free(p + Vector2(0, -tex.get_height() / 2.0), tex.get_width() * 0.55):
			continue
		_prop(tex, p, feet[h], tex.get_height() - 4)
		_reserve(p + Vector2(0, -tex.get_height() / 2.0), tex.get_width() * 0.6)
		placed += 1
		if randf() < 0.6:
			_crates(p + Vector2(randf_range(-60, 60), 30), 2, 30)
	# villagers to rescue, hidden in back alleys
	var vtries := 0
	var v := 0
	while v < 4 and vtries < 300:
		vtries += 1
		var p := _rand_point(150)
		if p.distance_to(spawn) < 350 or p.distance_to(plaza) < 250:
			continue
		var ok := true
		for o in get_tree().get_nodes_in_group("objective"):
			if o.global_position.distance_to(p) < 350:
				ok = false
		if not ok:
			continue
		var o := ObjectiveScript.new()
		o.setup("villager")
		o.position = p
		world.add_child(o)
		v += 1
	_chest(plaza + Vector2(-160, -120), ["potion_fire", "potion_storm", "coin", "coin", "coin"])
	_chest(_rand_point(200), ["potion_heal", "potion_frost", "coin"])
	_forest_fill(-0.55, OAKS, 30)
	_plants(70, ["bush1", "bush2", "leafy1", "cypress"], 30)
	_flowers(80)

func _reserve_line(a: Vector2, b: Vector2, r: float) -> void:
	var n := int(a.distance_to(b) / r)
	for i in n + 1:
		_reserve(a.lerp(b, float(i) / max(n, 1)), r)

func _build_beach() -> void:
	var shore := 9
	_fill(Rect2i(0, 0, W, shore - 3), DEEP)
	_fill(Rect2i(0, shore - 3, W, 3), WATER)
	for x in W:
		_cell(x, shore, Vector2i(1, 3))
	_fill(Rect2i(0, shore + 1, W, H - shore - 1), SAND)
	# sea wall in segments so the two wooden piers stay walkable
	var piers := [int(W * 0.22), int(W * 0.7)]
	var x0 := 0
	for px in piers:
		_fill(Rect2i(px, 1, 3, shore), PLANKS)
		_wall_rect(Rect2(x0 * TILE, 0, (px - x0) * TILE, shore * TILE + 8))
		x0 = px + 3
	_wall_rect(Rect2(x0 * TILE, 0, (W - x0) * TILE, shore * TILE + 8))
	spawn = Vector2(140, WORLD.y - 140)
	boss_pos = Vector2(int(W * 0.7) * TILE + 48, shore * TILE + 140)
	_reserve(spawn, 120)
	_reserve(boss_pos, 200)
	# pirate camps with campfires and loot crates
	for i in 4:
		var c := Vector2(randf_range(300, WORLD.x - 300), randf_range(shore * TILE + 200, WORLD.y - 200))
		if not _free(c, 40):
			continue
		_campfire(c)
		_crates(c, 4, 80)
		_reserve(c, 100)
	# blood barrels stacked near the piers / camps
	var spots := [Vector2(int(W * 0.22) * TILE + 48, shore * TILE + 90), Vector2(WORLD.x * 0.45, WORLD.y * 0.55), Vector2(WORLD.x - 260, WORLD.y - 220)]
	for s in spots:
		_objective("blood_barrel", s)
		_crates(s, 3, 70)
	for i in 30:
		var p := _rand_point(80)
		if p.y < shore * TILE + 60 or not _free(p, 20):
			continue
		match randi() % 5:
			0: _prop(_tex("rock_big"), p, Vector2(44, 16), 60)
			1: _prop(_tex("rock_med"), p, Vector2(40, 12), 30)
			2: _decor(_tex("bones"), p, Rect2(), true)
			3: _decor(_tex("reeds"), p)
			4: _decor(_tex("tallgrass2"), p)
	_chest(Vector2(WORLD.x * 0.5, shore * TILE + 120), ["potion_fire", "potion_fire", "coin", "coin"])
	_chest(_rand_point(220), ["potion_storm", "potion_heal", "coin"])
	for i in 24:
		var p := Vector2(randf_range(40, WORLD.x - 40), randf_range(WORLD.y - 160, WORLD.y - 40))
		if _free(p, 20):
			_tree(["oak1", "oak3", "pine2"].pick_random(), p)

func _build_ship() -> void:
	_fill(Rect2i(0, 0, W, H), DEEP)
	var deck := Rect2i(6, 10, W - 12, H - 20)
	_fill(deck, PLANKS)
	_fill(Rect2i(deck.end.x - 9, deck.position.y + 2, 7, deck.size.y - 4), PLANKS_LIGHT)   # captain's deck
	var d := Rect2(deck.position * TILE, deck.size * TILE)
	_wall_rect(Rect2(0, 0, WORLD.x, d.position.y + 10))
	_wall_rect(Rect2(0, d.end.y - 10, WORLD.x, WORLD.y - d.end.y + 10))
	_wall_rect(Rect2(0, 0, d.position.x + 10, WORLD.y))
	_wall_rect(Rect2(d.end.x - 10, 0, WORLD.x - d.end.x + 10, WORLD.y))
	for x in range(int(d.position.x), int(d.end.x), 96):
		_prop(_tex("rail"), Vector2(x + 48, d.position.y + 26), Vector2.ZERO, 30)
		_decor(_tex("rail"), Vector2(x + 48, d.end.y + 8))
	spawn = Vector2(d.position.x + 90, d.get_center().y)
	boss_pos = Vector2(d.end.x - 150, d.get_center().y)
	_reserve(spawn, 110)
	_reserve(boss_pos, 180)
	# masts
	for mx in [0.3, 0.55]:
		var p := Vector2(d.position.x + d.size.x * mx, d.get_center().y)
		_prop(_tex("log"), p, Vector2(22, 12), 92)
		_reserve(p, 80)
	for i in 4:
		var p := Vector2(d.position.x + d.size.x * (0.2 + i * 0.17), d.position.y + (90 if i % 2 == 0 else d.size.y - 70))
		_objective("crystal", p)
	for i in 10:
		var p := Vector2(randf_range(d.position.x + 60, d.end.x - 250), randf_range(d.position.y + 60, d.end.y - 50))
		if _free(p, 20):
			var b := BreakableScript.new()
			b.setup("barrel" if randf() < 0.6 else "crate")
			b.position = p
			world.add_child(b)
	for i in 6:
		var a := TAU * i / 6.0
		_lamp(boss_pos + Vector2(cos(a) * 120, sin(a) * 80))
	_chest(Vector2(d.position.x + 200, d.position.y + 70), ["potion_heal", "potion_heal", "potion_fire", "coin"])
	_chest(Vector2(d.position.x + 420, d.end.y - 60), ["potion_storm", "potion_frost", "coin"])

# ================================================================ actors

func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = spawn
	world.add_child(player)
	player.set_camera_limits(WORLD)
	player.died.connect(_on_player_died)
	var lantern := PointLight2D.new()
	lantern.texture = Game.glow_tex
	lantern.texture_scale = 4.4
	lantern.color = Color(1.0, 0.92, 0.75)
	lantern.energy = 0.75
	lantern.position = Vector2(0, -14)
	player.add_child(lantern)

func _spawn_enemies() -> void:
	var table: Array = cfg["enemies"]
	var groups := 10
	var placed := 0
	var tries := 0
	while placed < groups and tries < 400:
		tries += 1
		var p := _rand_point(120)
		if p.distance_to(spawn) < 380.0 or p.distance_to(boss_pos) < 200.0:
			continue
		if cfg["theme"] == "beach" and p.y < 360:
			continue
		placed += 1
		for k in randi_range(1, 3):
			spawn_enemy(_pick(table), p + Vector2(randf_range(-40, 40), randf_range(-30, 30)))

func _pick(table: Array) -> String:
	var r := randf()
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return table[0][0]

func spawn_enemy(kind: String, pos: Vector2, minion: bool = false) -> Enemy:
	var g := GruntScript.new()
	g.setup(kind)
	g.position = pos
	world.add_child(g)
	g.player = player
	if minion:
		g.add_to_group("minion")
		g.call_deferred("_aggro")
	return g

func _spawn_boss() -> void:
	boss = BossScript.new()
	boss.setup(cfg["boss"])
	boss.position = boss_pos
	world.add_child(boss)
	boss.player = player
	boss.add_to_group("objective")
	boss.engaged.connect(func(b): hud.show_boss(b, b.D["title"]))
	Fx.burst(boss_pos, Color(0.9, 0.2, 0.25), 120, 0.6, 4)
	Fx.glow(boss_pos, Color(0.9, 0.2, 0.25), 200, 1.0)
	Game.play("roar")
	Game.shake(5.0)

# ================================================================ mission flow

func on_enemy_killed(e: Enemy) -> void:
	if cfg["objective"]["type"] == "kill" and not objective_done and not e.is_in_group("minion"):
		progress += 1
		_update_objective()

func on_objective_progress() -> void:
	if objective_done:
		return
	progress += 1
	_update_objective()

func _update_objective() -> void:
	var o: Dictionary = cfg["objective"]
	if not objective_done and progress >= o["count"]:
		objective_done = true
		hud.set_objective("Defeat the boss!", 0, 0)
		Game.message.emit(cfg["boss_call"])
		_spawn_boss()
	elif not objective_done:
		hud.set_objective(o["label"], progress, o["count"])

func on_boss_killed(_b: Enemy) -> void:
	if finished:
		return
	finished = true
	hud.set_objective("Victory!", 0, 0)
	await get_tree().create_timer(2.8).timeout
	var reward: String = cfg["reward"]
	var last := Game.chapter >= Chapters.LIST.size() - 1
	if reward != "":
		Game.unlock_weapon(reward)
	if not last:
		Game.chapter += 1
		Game.unlocked = max(Game.unlocked, Game.chapter + 1)
	Game.save_game()
	var text: String = cfg["outro"]
	if reward != "":
		text += "\n\nNEW WEAPON: %s — %s\n(%s to switch weapons)" % [Game.WEAPONS[reward]["name"], Game.WEAPONS[reward]["desc"], Game.prompt("switch_weapon")]
	var story := StoryScript.new()
	story.setup("Chapter complete", text, "Return to menu" if last else "Continue")
	story.closed.connect(func(): Game.goto("res://scenes/menu.tscn" if last else "res://scenes/level.tscn"))
	add_child(story)

func _on_player_died(_p: Actor) -> void:
	if finished:
		return
	finished = true
	await get_tree().create_timer(1.3).timeout
	Game.load_game()   # restore inventory from the start of the chapter
	hud.show_death()

func spawn_pickup(id: String, pos: Vector2, pop: bool = false) -> void:
	call_deferred("_spawn_pickup_now", id, pos, pop)

func _spawn_pickup_now(id: String, pos: Vector2, pop: bool) -> void:
	var p := PickupScript.new()
	p.setup(id, pop)
	p.position = pos
	world.add_child(p)

func summon_zombies(pos: Vector2, n: int) -> void:
	for i in n:
		spawn_enemy("zombie", pos + Vector2.from_angle(randf() * TAU) * 70.0, true)

# ================================================================ atmosphere

func _process(_delta: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	for t in trees:
		var body: Node2D = t[0]
		var s: Sprite2D = t[1]
		var dy := body.position.y - pp.y
		var hidden: bool = dy > 6.0 and dy < s.texture.get_height() - 20.0 and abs(body.position.x - pp.x) < 40.0
		s.modulate.a = move_toward(s.modulate.a, 0.45 if hidden else 1.0, 0.08)

func _atmosphere() -> void:
	var dim := CanvasModulate.new()
	dim.color = cfg["night"]
	add_child(dim)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var p := CPUParticles2D.new()
	p.amount = 40
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(360, 220)
	p.gravity = Vector2.ZERO
	p.spread = 180.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 14.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.z_index = 80
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 1))
	g.add_point(0.7, Color(1, 1, 1, 0.8))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g
	match cfg["theme"]:
		"farm":       # embers from the burning fields
			p.color = Color(1.0, 0.55, 0.2)
			p.gravity = Vector2(4, -14)
			p.material = add
		"forest":     # fireflies
			p.color = Color(0.85, 1.0, 0.45)
			p.material = add
		"town":       # drifting ash
			p.color = Color(0.75, 0.75, 0.8)
			p.gravity = Vector2(6, 10)
		"beach":      # sea spray
			p.color = Color(0.85, 0.95, 1.0)
			p.gravity = Vector2(-12, 4)
		"ship":       # rain
			p.amount = 120
			p.lifetime = 0.8
			p.preprocess = 1.0
			p.direction = Vector2(-0.3, 1)
			p.spread = 4.0
			p.gravity = Vector2(-60, 500)
			p.initial_velocity_min = 200.0
			p.initial_velocity_max = 260.0
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.0
			p.color = Color(0.7, 0.75, 0.9, 0.6)
			p.position = Vector2(0, -200)
			_lightning_loop(dim)
	player.add_child(p)

func _lightning_loop(dim: CanvasModulate) -> void:
	var base: Color = cfg["night"]
	while is_inside_tree():
		await get_tree().create_timer(randf_range(5.0, 11.0)).timeout
		if not is_inside_tree():
			return
		dim.color = Color(1.4, 1.4, 1.6)
		Game.play("lightning", 0.2, -10)
		await get_tree().create_timer(0.07).timeout
		dim.color = base
		await get_tree().create_timer(0.1).timeout
		dim.color = Color(1.2, 1.2, 1.4)
		await get_tree().create_timer(0.05).timeout
		dim.color = base
