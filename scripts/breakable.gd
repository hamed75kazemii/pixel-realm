extends StaticBody2D
## Crates and barrels. Smash them for coins and potions.

const KINDS := {
	"crate":  {"tex": "res://assets/world/crate_sheet.png",  "rect": Rect2(0, 0, 32, 32), "hp": 12.0},
	"barrel": {"tex": "res://assets/world/barrel_sheet.png", "rect": Rect2(0, 0, 32, 48), "hp": 10.0},
}

var kind := "crate"
var hp := 10.0
var dead := false
var hit_radius := 12.0
var sprite: Sprite2D

func setup(k: String) -> void:
	kind = k

func _ready() -> void:
	add_to_group("hittable")
	add_to_group("breakable")
	var d: Dictionary = KINDS[kind]
	hp = d["hp"]
	var sh := Sprite2D.new()
	sh.texture = Game.shadow_tex
	sh.scale = Vector2(0.7, 0.3)
	add_child(sh)
	sprite = Sprite2D.new()
	var a := AtlasTexture.new()
	a.atlas = load(d["tex"])
	a.region = d["rect"]
	sprite.texture = a
	sprite.offset = Vector2(0, -d["rect"].size.y / 2.0 + 3)
	add_child(sprite)
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(22, 12)
	shape.shape = r
	shape.position = Vector2(0, -4)
	add_child(shape)

func center() -> Vector2:
	return global_position + Vector2(0, -10)

func receive_hit(info: Dictionary) -> void:
	if dead:
		return
	hp -= info["damage"]
	Game.play("break" if hp <= 0.0 else "hit", 0.15, -4)
	Fx.sparks(center(), Color(0.6, 0.42, 0.25), 8, 110)
	if hp > 0.0:
		var tw := create_tween()
		tw.tween_property(sprite, "rotation", 0.12, 0.04)
		tw.tween_property(sprite, "rotation", -0.08, 0.05)
		tw.tween_property(sprite, "rotation", 0.0, 0.05)
		return
	dead = true
	var main := get_tree().current_scene
	main.spawn_pickup("coin", global_position, true)
	if randf() < 0.6:
		main.spawn_pickup("coin", global_position, true)
	if randf() < 0.5:
		main.spawn_pickup(Game.SPELL_ORDER.pick_random(), global_position, true)
	Fx.sparks(center(), Color(0.55, 0.38, 0.22), 18, 170)
	queue_free()
