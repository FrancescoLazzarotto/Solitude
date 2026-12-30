extends RefCounted
## Arredi della citta' (`props.furniture` nei dati, generati da tools/make_city.py): case, banchi, scaffali, macchine...
## Solo aspetto: l'ingombro sta nei solidi con materiale "prop", gli stessi che vedono fisica e validatore.
## Tutti gli arredi di un riquadro finiscono in UNA mesh opaca, piu' una per le luci: decine di oggetti, due draw call.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const MeshBake := preload("res://scripts/mesh_bake.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const CELL := 14.0

const WOOD := Color(0.42, 0.29, 0.19)
const DARK := Color(0.25, 0.18, 0.14)
const IRON := Color(0.27, 0.28, 0.32)
const BRASS := Color(0.75, 0.56, 0.26)
const PLASTER := Color(0.78, 0.74, 0.68)
const PAPER := Color(0.88, 0.8, 0.6)
const STONE := Color(0.46, 0.46, 0.5)
const LEAF := Color(0.2, 0.42, 0.2)
const KINDS := ["house", "barrel", "crate", "crates", "table", "desk", "bench", "stall", "lamp", "statue", "mold", "shelf", "press", "kiln",
	"planter", "cart", "machine", "pipe", "sacks", "rug", "banner", "sign", "scaffold", "bookpile", "easel",
	"tree", "column", "fountain", "telescope", "globe", "anvil", "minecart", "support", "trellis",
	"pine", "rock", "boat", "mast", "windmill", "reef"]


## Ritorna {quartiere: materiale delle sue luci}: si ravvivano quando il quartiere torna in funzione.
static func build(parent: Node3D, items: Array, paint: Material) -> Dictionary:
	var groups := {}   # "quartiere|riquadro" -> arredi
	var lamps := {}
	for it: Dictionary in items:
		if str(it.get("kind", "")) not in KINDS:
			continue
		var key := "%s|%d|%d" % [str(it.get("zone", "")), floori(float(it["pos"][0]) / CELL), floori(float(it["pos"][2]) / CELL)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(it)
	for key: String in groups:
		var zone := key.get_slice("|", 0)
		if not lamps.has(zone):
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.emission_enabled = true
			m.emission = Color(1.0, 0.72, 0.38)
			m.emission_energy_multiplier = 0.25
			lamps[zone] = m
		var pair := _meshes(key, groups[key])
		for part: Array in [[pair[0], paint, true], [pair[1], lamps[zone], false]]:
			if part[0] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Furniture_" + key.replace("|", "_").replace("-", "m") + ("" if part[2] else "_glow")
			mi.mesh = part[0]
			mi.material_override = part[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
	return lamps


## [pezzi opachi, pezzi luminosi] di un riquadro (null = niente): gia' pronti in meshes.bin, o composti adesso.
static func _meshes(key: String, items: Array) -> Array:
	var a := "arredi/" + key
	if MeshBake.has(a) and MeshBake.has(a + "/luci"):
		return [MeshBake.take(a), MeshBake.take(a + "/luci")]
	var solid := MeshKit.new()
	solid.matters = true
	var glow := MeshKit.new()
	for it: Dictionary in items:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))), Vector3(float(it["pos"][0]), float(it["pos"][1]), float(it["pos"][2])))
		solid.base = xf
		glow.base = xf
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(it["pos"]))
		_draw(str(it["kind"]), solid, glow, it, rng)
	return [MeshBake.keep(a, solid.mesh() if solid.faces > 0 else null), MeshBake.keep(a + "/luci", glow.mesh() if glow.faces > 0 else null)]


## Un arredo, con il davanti verso +z e la base a quota 0. `s` = pezzi opachi, `g` = pezzi luminosi.
static func _draw(kind: String, s: RefCounted, g: RefCounted, it: Dictionary, rng: RandomNumberGenerator) -> void:
	var c := Color.WHITE
	if it.has("color"):
		c = Color(float(it["color"][0]), float(it["color"][1]), float(it["color"][2]))
	var size: Array = it.get("size", [1.0, 1.0, 1.0])
	var w := float(size[0])
	var h := float(size[1])
	var d := float(size[2])
	match kind:
		"house": _house(s, g, w, h, d, c, rng)
		"barrel":
			_barrel(s, Vector3.ZERO, rng)
		"crate":
			_crate(s, Vector3.ZERO, 0.66, rng)
		"crates":
			_crate(s, Vector3(-0.34, 0, -0.05), 0.62, rng)
			_crate(s, Vector3(0.36, 0, 0.04), 0.6, rng)
			_crate(s, Vector3(-0.02, 0.62, -0.02), 0.52, rng)
		"table", "desk":
			s.planks = true
			s.box(Vector3(1.42, 0.08, 0.68), 0.03, Vector3(0, 0.74, 0), WOOD)
			s.planks = false
			for x: float in [-0.6, 0.6]:
				for z: float in [-0.24, 0.24]:
					s.box(Vector3(0.09, 0.7, 0.09), 0.02, Vector3(x, 0.35, z), DARK)
			for i in range(4):   # carte e un paio di libri
				s.box(Vector3(rng.randf_range(0.2, 0.34), 0.012, rng.randf_range(0.22, 0.3)), 0.0, Vector3(rng.randf_range(-0.5, 0.5), 0.79 + 0.008 * i, rng.randf_range(-0.16, 0.16)), PAPER, Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))
			s.box(Vector3(0.2, 0.07, 0.28), 0.01, Vector3(0.5, 0.83, 0.05), Color(0.45, 0.2, 0.2), Basis(Vector3.UP, 0.3))
			if kind == "desk":   # leggio, calamaio e candela
				s.box(Vector3(0.5, 0.04, 0.36), 0.01, Vector3(-0.2, 0.92, -0.08), PAPER, Basis(Vector3.RIGHT, 0.5))
				s.frustum(0.05, 0.04, 0.08, 6, Vector3(0.22, 0.78, 0.2), IRON)
				s.frustum(0.03, 0.03, 0.14, 6, Vector3(-0.58, 0.78, 0.18), Color(0.9, 0.86, 0.75))
				g.frustum(0.03, 0.0, 0.1, 5, Vector3(-0.58, 0.92, 0.18), Color(1.0, 0.8, 0.45))
		"bench":
			for z: float in [-0.14, 0.0, 0.14]:   # tre assi, ognuna con la sua tinta
				s.box(Vector3(1.42 + rng.randf_range(-0.04, 0.04), 0.07, 0.13), 0.025, Vector3(0, 0.45, z), WOOD.lightened(rng.randf_range(0.0, 0.1)))
			for x: float in [-0.52, 0.52]:
				s.box(Vector3(0.12, 0.42, 0.36), 0.03, Vector3(x, 0.21, 0), STONE)
		"stall":
			s.planks = true
			s.box(Vector3(1.9, 0.85, 0.7), 0.04, Vector3(0, 0.42, 0.1), WOOD)
			s.planks = false
			s.box(Vector3(1.98, 0.07, 0.86), 0.02, Vector3(0, 0.88, 0.1), DARK)
			for x: float in [-0.92, 0.92]:
				s.box(Vector3(0.08, 2.0, 0.08), 0.02, Vector3(x, 1.0, -0.4), DARK)
				s.box(Vector3(0.08, 1.75, 0.08), 0.02, Vector3(x, 0.87, 0.42), DARK)
			for i in range(6):   # tenda a strisce
				s.box(Vector3(0.335, 0.05, 1.1), 0.01, Vector3(-0.835 + 0.334 * i, 1.92, 0.05), c if i % 2 == 0 else PLASTER, Basis(Vector3.RIGHT, 0.26))
			for i in range(5):   # merce
				var p := Vector3(-0.7 + 0.35 * i, 0.92, 0.1 + rng.randf_range(-0.12, 0.12))
				if i % 2 == 0:
					s.frustum(0.12, 0.09, 0.16, 7, p, c.lerp(BRASS, 0.5))
				else:
					s.box(Vector3(0.2, 0.12, 0.2), 0.03, p + Vector3(0, 0.06, 0), PAPER)
		"lamp":
			s.frustum(0.13, 0.1, 0.12, 6, Vector3.ZERO, IRON)
			s.frustum(0.045, 0.035, 2.1, 6, Vector3(0, 0.1, 0), IRON)
			s.box(Vector3(0.34, 0.04, 0.05), 0.01, Vector3(0, 1.95, 0), IRON)
			s.frustum(0.2, 0.03, 0.16, 6, Vector3(0, 2.5, 0), IRON)
			s.frustum(0.08, 0.15, 0.08, 6, Vector3(0, 2.16, 0), IRON)
			g.frustum(0.12, 0.17, 0.28, 6, Vector3(0, 2.23, 0), Color(1.0, 0.86, 0.55))
		"statue", "mold":
			# Calchi del Cartografo: interi sul piedistallo, o ancora a meta' nello stampo.
			var body := PLASTER if kind == "statue" else PLASTER.darkened(0.12)
			var y := 0.34
			s.box(Vector3(0.72, 0.34, 0.72), 0.06, Vector3(0, 0.17, 0), STONE if kind == "statue" else WOOD)
			if kind == "mold":
				s.lathe(PackedVector2Array([Vector2(0.0, y), Vector2(0.24, y + 0.02), Vector2(0.31, y + 0.2), Vector2(0.27, y + 0.42), Vector2(0.17, y + 0.56), Vector2(0.0, y + 0.6)]), 16, Vector3.ZERO, body.darkened(0.12), body)
			if kind == "statue":   # il robot, di gesso: testa a uovo, visiera, braccia lungo i fianchi, i segni del tempo
				s.box(Vector3(0.6, 0.08, 0.6), 0.03, Vector3(0, 0.36, 0), STONE.lightened(0.12))
				s.lathe(PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.22, 0.52), Vector2(0.265, 0.6), Vector2(0.27, 0.72), Vector2(0.21, 0.88), Vector2(0.0, 0.95)]), 16, Vector3.ZERO, body.darkened(0.14), body)
				s.lathe(PackedVector2Array([Vector2(0.0, 0.86), Vector2(0.17, 0.87), Vector2(0.27, 0.95), Vector2(0.3, 1.07), Vector2(0.27, 1.2), Vector2(0.17, 1.29), Vector2(0.0, 1.32)]), 18, Vector3.ZERO, body.darkened(0.08), body.lightened(0.1))
				s.box(Vector3(0.4, 0.17, 0.1), 0.045, Vector3(0, 1.06, 0.245), body.darkened(0.42))
				for sx: float in [-1.0, 1.0]:
					s.box(Vector3(0.07, 0.08, 0.04), 0.02, Vector3(0.09 * sx, 1.07, 0.3), body.lightened(0.05))
					s.blob(0.105, Vector3(0.3 * sx, 0.75, 0.0), body.darkened(0.1), body, 1.1, 0.0, 0, 10)
					s.blob(0.085, Vector3(0.32 * sx, 0.6, 0.05), body.darkened(0.16), body.darkened(0.04), 1.15, 0.0, 0, 10)
					s.box(Vector3(0.19, 0.13, 0.28), 0.05, Vector3(0.125 * sx, 0.46, 0.03), body.darkened(0.1))
				s.frustum(0.035, 0.03, 0.14, 7, Vector3(0, 1.3, 0), body)
				s.blob(0.05, Vector3(0, 1.46, 0), body, body.lightened(0.1), 1.0, 0.0, 0, 9)
				if rng.randf() < 0.6:   # la crepa sulla spalla, e i cocci
					for i in range(3):
						s.box(Vector3(0.022, 0.13, 0.03), 0.006, Vector3(0.12 + 0.045 * (i % 2), 0.86 - 0.1 * i, 0.225 + 0.012 * i), body.darkened(0.6), Basis(Vector3.BACK, 0.5 - 0.9 * (i % 2)))
					for i in range(3):
						s.boulder(rng.randf_range(0.04, 0.075), Vector3(rng.randf_range(-0.28, 0.28), 0.4, 0.27), body.darkened(0.08), rng.randi())
			else:
				for sx: float in [-1.0, 1.0]:
					s.box(Vector3(0.1, 0.95, 0.66), 0.03, Vector3(0.33 * sx, 0.8, 0), DARK)
					s.box(Vector3(0.14, 0.08, 0.7), 0.02, Vector3(0.33 * sx, 1.05, 0), IRON)
		"shelf":
			s.planks = true
			s.box(Vector3(1.94, 1.78, 0.1), 0.02, Vector3(0, 0.89, -0.18), DARK)
			s.planks = false
			for x: float in [-0.94, 0.94]:
				s.box(Vector3(0.08, 1.8, 0.44), 0.02, Vector3(x, 0.9, 0), WOOD)
			for row in range(4):
				s.box(Vector3(1.88, 0.05, 0.42), 0.01, Vector3(0, 0.08 + 0.56 * row, 0), WOOD)
				if row == 3:
					break
				var x := -0.86
				while x < 0.8:
					var bw := rng.randf_range(0.07, 0.15)
					if rng.randf() < 0.18:
						x += 0.16
						continue
					var bh := rng.randf_range(0.28, 0.44)
					var bc: Color = LevelArt.BOOK_COLORS[rng.randi() % LevelArt.BOOK_COLORS.size()] if not it.has("color") else c.lerp(PAPER, rng.randf_range(0.0, 0.6))
					s.box(Vector3(bw * 0.92, bh, 0.28), 0.01, Vector3(x + bw * 0.5, 0.11 + 0.56 * row + bh * 0.5, 0.03), bc)
					x += bw
		"press":
			s.box(Vector3(1.9, 0.5, 1.36), 0.08, Vector3(0, 0.25, 0), IRON)
			for x: float in [-0.78, 0.78]:
				s.box(Vector3(0.2, 1.6, 0.3), 0.04, Vector3(x, 0.95, -0.2), IRON.darkened(0.2))
			s.box(Vector3(1.9, 0.3, 0.44), 0.06, Vector3(0, 1.72, -0.2), IRON)
			s.frustum(0.12, 0.12, 0.7, 8, Vector3(0, 1.0, -0.2), BRASS)
			s.box(Vector3(0.9, 0.16, 0.8), 0.04, Vector3(0, 1.0, -0.05), BRASS.darkened(0.3))
			_gear(s, Vector3(0.98, 1.2, 0.2), 0.34, BRASS)
			g.box(Vector3(0.8, 0.04, 0.6), 0.01, Vector3(0, 0.52, 0.1), Color(1.0, 0.45, 0.2))
		"kiln":
			s.frustum(0.72, 0.62, 0.8, 9, Vector3.ZERO, Color(0.5, 0.3, 0.24))
			s.frustum(0.62, 0.26, 0.6, 9, Vector3(0, 0.8, 0), Color(0.44, 0.27, 0.22))
			s.frustum(0.2, 0.17, 0.7, 7, Vector3(0, 1.4, 0), STONE)
			s.box(Vector3(0.62, 0.52, 0.14), 0.05, Vector3(0, 0.46, 0.64), STONE)
			g.box(Vector3(0.4, 0.32, 0.06), 0.04, Vector3(0, 0.44, 0.7), Color(1.0, 0.5, 0.18))
		"planter":
			s.box(Vector3(1.42, 0.42, 0.44), 0.05, Vector3(0, 0.21, 0), STONE)
			s.box(Vector3(1.26, 0.04, 0.3), 0.0, Vector3(0, 0.42, 0), DARK)
			for i in range(9):
				var p := Vector3(rng.randf_range(-0.56, 0.56), 0.42, rng.randf_range(-0.1, 0.1))
				s.frustum(0.09, 0.0, rng.randf_range(0.22, 0.42), 4, p, LEAF.lightened(rng.randf_range(0.0, 0.2)), Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), 0.35))
				if i % 3 == 0:
					s.frustum(0.06, 0.03, 0.06, 5, p + Vector3(0, 0.34, 0), c)
		"cart":
			s.planks = true
			s.box(Vector3(1.3, 0.1, 0.8), 0.02, Vector3(0, 0.46, 0), WOOD)
			s.planks = false
			for z: float in [-0.38, 0.38]:
				s.box(Vector3(1.3, 0.24, 0.06), 0.02, Vector3(0, 0.62, z), WOOD.lightened(0.08))
				s.frustum(0.32, 0.32, 0.07, 10, Vector3(-0.2, 0.32, z * 1.12 - 0.035), DARK, Basis(Vector3.RIGHT, PI * 0.5))
			for z: float in [-0.3, 0.3]:
				s.box(Vector3(0.7, 0.06, 0.06), 0.02, Vector3(0.9, 0.5, z), DARK)
			_sack(s, Vector3(-0.3, 0.52, 0.05), rng)
			_sack(s, Vector3(0.2, 0.52, -0.08), rng)
		"machine":
			s.box(Vector3(1.86, 0.9, 1.2), 0.1, Vector3(0, 0.45, -0.1), IRON)
			s.frustum(0.5, 0.42, 0.7, 10, Vector3(-0.35, 0.9, -0.1), BRASS.darkened(0.25))
			s.frustum(0.44, 0.1, 0.24, 10, Vector3(-0.35, 1.6, -0.1), BRASS)
			_gear(s, Vector3(0.55, 1.0, 0.52), 0.36, BRASS)
			_gear(s, Vector3(0.12, 0.62, 0.52), 0.26, IRON.lightened(0.2))
			s.frustum(0.1, 0.1, 1.0, 7, Vector3(0.62, 0.9, -0.3), IRON.lightened(0.1))
			g.frustum(0.13, 0.13, 0.05, 10, Vector3(-0.35, 1.2, 0.4), Color(0.6, 0.95, 1.0), Basis(Vector3.RIGHT, PI * 0.5))
		"pipe":   # corre lungo il muro per `size.x` metri
			s.frustum(0.12, 0.12, w, 8, Vector3(-w * 0.5, 0.5, 0), BRASS.darkened(0.3), Basis(Vector3.BACK, -PI * 0.5))
			var n := maxi(2, int(w / 1.5))
			for i in range(n):
				var x := -w * 0.5 + w * (i + 0.5) / n
				s.frustum(0.17, 0.17, 0.12, 8, Vector3(x - 0.06, 0.5, 0), BRASS, Basis(Vector3.BACK, -PI * 0.5))
				s.box(Vector3(0.1, 0.42, 0.12), 0.02, Vector3(x, 0.21, 0), IRON)
		"sacks":
			for p: Vector3 in [Vector3(-0.2, 0, 0.1), Vector3(0.22, 0, 0.05), Vector3(0, 0, -0.22), Vector3(0.02, 0.34, 0.0)]:
				_sack(s, p, rng)
		"rug":
			s.matters = false
			s.box(Vector3(w, 0.02, d), 0.0, Vector3(0, 0.012, 0), c)
			for k: float in [0.92, 0.72]:
				s.box(Vector3(w * k, 0.004, d - w * (1.0 - k)), 0.0, Vector3(0, 0.024 + (1.0 - k) * 0.02, 0), c.lightened(0.25) if k > 0.8 else c.darkened(0.15))
			s.matters = true
		"banner":   # appeso al muro, a 3.6 m
			s.box(Vector3(1.1, 0.07, 0.07), 0.02, Vector3(0, 3.7, 0.08), DARK)
			s.box(Vector3(0.92, 1.9, 0.03), 0.0, Vector3(0, 2.72, 0.07), c)
			s.box(Vector3(0.7, 0.06, 0.04), 0.0, Vector3(0, 3.35, 0.08), c.lightened(0.35))
			s.frustum(0.24, 0.24, 0.03, 4, Vector3(0, 2.75, 0.08), BRASS, Basis(Vector3.RIGHT, PI * 0.5))
			for x: float in [-0.23, 0.23]:
				s.frustum(0.32, 0.0, 0.4, 4, Vector3(x, 1.78, 0.07), c, Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(1, 1, 0.08)))
		"sign":
			s.box(Vector3(0.09, 1.3, 0.09), 0.02, Vector3(0, 0.65, 0), DARK)
			for i in range(2):
				var y := 1.18 - 0.3 * i
				s.box(Vector3(0.72, 0.2, 0.06), 0.02, Vector3(0.12 * (1 - 2 * i), y, 0.05), WOOD.lightened(0.1), Basis(Vector3.UP, 0.25 * (1 - 2 * i)))
		"scaffold":
			for x: float in [-1.15, 1.15]:
				for z: float in [-0.4, 0.4]:
					s.box(Vector3(0.09, 2.5, 0.09), 0.02, Vector3(x, 1.25, z), WOOD)
			for y: float in [1.2, 2.3]:
				s.box(Vector3(2.45, 0.07, 0.95), 0.01, Vector3(0, y, 0), WOOD.lightened(0.1))
			s.box(Vector3(2.7, 0.07, 0.05), 0.01, Vector3(0, 0.62, 0.42), DARK, Basis(Vector3.BACK, 0.42))
			_crate(s, Vector3(0.6, 1.24, 0), 0.4, rng)
			_barrel(s, Vector3(-0.6, 0, 0), rng)
		"bookpile":
			var y := 0.0
			for i in range(rng.randi_range(4, 8)):
				var t := rng.randf_range(0.05, 0.1)
				s.box(Vector3(0.36, t, 0.27), 0.01, Vector3(rng.randf_range(-0.04, 0.04), y + t * 0.5, 0), LevelArt.BOOK_COLORS[rng.randi() % LevelArt.BOOK_COLORS.size()], Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
				y += t
		"tree":   # chioma tonda fatta di piu' nuvole, piu' chiara in alto
			var trunk := PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.2, 0.12), Vector2(0.14, 0.5), Vector2(0.12, 1.3)])
			s.lathe(trunk, 8, Vector3.ZERO, DARK, DARK.lightened(0.2), Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)), 0.08, 2)
			var leaf := LEAF if not it.has("color") else c
			var low := leaf.darkened(0.3).lerp(Color(0.12, 0.25, 0.32), 0.25)
			var high := leaf.lightened(0.16).lerp(Color(0.75, 0.8, 0.35), 0.22)
			var turn := rng.randf() * TAU
			s.blob(0.8, Vector3(0, 1.75, 0), low, high, 0.82, 0.07, rng.randi(), 12)
			for i in range(4):
				var a := turn + TAU * i / 4.0 + rng.randf_range(-0.3, 0.3)
				var r := rng.randf_range(0.42, 0.58)
				s.blob(r, Vector3(sin(a) * 0.62, 1.4 + 0.22 * (i % 2), cos(a) * 0.62), low, high.darkened(0.05), 0.85, 0.08, rng.randi(), 10)
			s.blob(0.46, Vector3(sin(turn) * 0.2, 2.3, cos(turn) * 0.2), low.lerp(high, 0.45), high.lightened(0.08), 0.85, 0.08, rng.randi(), 10)
		"pine":   # un abete: gonne morbide, l'orlo scuro e la punta chiara
			s.lathe(PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.14, 0.14), Vector2(0.11, 0.8)]), 7, Vector3.ZERO, DARK, DARK.lightened(0.15))
			var tall_k := rng.randf_range(0.9, 1.25)
			var deep := Color(0.1, 0.27, 0.24)
			for i in range(5):
				var r := (1.0 - 0.17 * i) * rng.randf_range(0.93, 1.07)
				var hh := 0.72 * tall_k
				var skirt := PackedVector2Array([Vector2(r * 0.55, 0.1), Vector2(r * 0.97, -0.03), Vector2(r, 0.05), Vector2(r * 0.6, hh * 0.42), Vector2(r * 0.16, hh), Vector2(0.0, hh * 1.04)])
				s.lathe(skirt, 11, Vector3(0, (0.42 + 0.4 * i) * tall_k, 0), deep.lightened(0.02 * i), Color(0.28, 0.5, 0.3).lightened(0.05 * i), Basis(Vector3.UP, i * 0.9), 0.07, i + rng.randi() % 50)
		"rock":   # un masso con due compagni piu' piccoli
			for q: Array in [[Vector3.ZERO, 0.68, 0.95], [Vector3(0.47, 0, 0.3), 0.34, 0.9], [Vector3(-0.44, 0, 0.34), 0.27, 0.8]]:
				s.boulder(q[1], q[0], STONE.lightened(rng.randf_range(0.0, 0.08)), rng.randi(), q[2], 0.85)
		"reef":   # scogli che spuntano dall'acqua (base sotto il pelo del mare)
			for i in range(3):
				var a := TAU * i / 3.0 + rng.randf()
				var r := rng.randf_range(0.45, 0.8) * (1.25 if i == 0 else 0.7)
				var q := Vector3(sin(a), 0, cos(a)) * (0.0 if i == 0 else 0.85)
				var up := rng.randf_range(0.5, 0.85) * r
				s.boulder(r * 1.2, q, STONE.darkened(0.2), rng.randi(), (0.75 + up) / (r * 1.75), 0.5, Color(0.3, 0.4, 0.3))
		"boat":   # una barca a remi: fianchi aperti, panche, prua
			for sx: float in [-1.0, 1.0]:
				for i in range(2):
					s.box(Vector3(0.07, 0.2, 2.1), 0.02, Vector3((0.4 + 0.1 * i) * sx, 0.16 + 0.18 * i, 0.1), (Color(0.3, 0.46, 0.5) if i == 1 else WOOD), Basis(Vector3.BACK, -0.3 * sx))
				s.box(Vector3(0.07, 0.36, 0.72), 0.02, Vector3(0.25 * sx, 0.26, -1.18), Color(0.3, 0.46, 0.5), Basis(Vector3.UP, -0.72 * sx))
			s.box(Vector3(0.86, 0.06, 2.0), 0.01, Vector3(0, 0.1, 0.1), WOOD.darkened(0.2))
			s.box(Vector3(0.94, 0.36, 0.07), 0.02, Vector3(0, 0.27, 1.13), WOOD)
			for z: float in [-0.35, 0.5]:
				s.box(Vector3(0.9, 0.05, 0.24), 0.01, Vector3(0, 0.3, z), WOOD.lightened(0.15))
			s.box(Vector3(0.05, 0.05, 1.9), 0.01, Vector3(0.18, 0.37, 0.0), WOOD.lightened(0.25), Basis(Vector3.UP, 0.25))
		"mast":   # un albero maestro spezzato, col pennone storto e un lembo di vela
			s.frustum(0.34, 0.26, 0.2, 8, Vector3.ZERO, DARK)
			s.frustum(0.15, 0.1, 3.4, 8, Vector3.ZERO, WOOD, Basis(Vector3.BACK, 0.09))
			s.box(Vector3(2.3, 0.1, 0.1), 0.02, Vector3(-0.22, 2.5, 0), WOOD.darkened(0.15), Basis(Vector3.BACK, 0.2))
			for i in range(4):
				s.box(Vector3(0.42, 0.9 - 0.16 * i, 0.03), 0.0, Vector3(-1.05 + 0.44 * i, 1.86 + 0.13 * i, 0.03), Color(0.74, 0.7, 0.62).darkened(0.05 * i), Basis(Vector3.BACK, 0.2))
			for i in range(3):
				s.box(Vector3(0.03, 0.03, 2.2), 0.0, Vector3(-0.1, 1.2, 0.0), DARK, Basis(Vector3.UP, 1.2 + 2.0 * i) * Basis(Vector3.RIGHT, 0.95))
		"windmill":   # un mulino basso: le pale stanno ferme, il vento qui lo si vede altrove
			s.frustum(0.8, 0.52, 2.0, 8, Vector3.ZERO, PLASTER)
			s.frustum(0.86, 0.82, 0.2, 8, Vector3.ZERO, STONE)
			s.frustum(0.66, 0.05, 0.75, 8, Vector3(0, 2.0, 0), Color(0.5, 0.27, 0.22))
			s.box(Vector3(0.44, 0.86, 0.1), 0.03, Vector3(0, 0.43, 0.76), DARK)
			g.box(Vector3(0.26, 0.26, 0.06), 0.02, Vector3(0, 1.42, 0.64), Color(1.0, 0.8, 0.45))
			for i in range(4):
				var b := Basis(Vector3.BACK, PI * 0.5 * i + 0.4)
				s.box(Vector3(0.08, 1.35, 0.05), 0.01, Vector3(0, 1.95, 0.86) + b * Vector3(0, 0.68, 0), WOOD, b)
				s.box(Vector3(0.34, 0.95, 0.03), 0.0, Vector3(0, 1.95, 0.88) + b * Vector3(0.17, 0.82, 0), PAPER, b)
		"column":   # una colonna spezzata, col pezzo caduto accanto
			s.box(Vector3(0.72, 0.16, 0.72), 0.04, Vector3(0, 0.08, 0), STONE)
			var tall := rng.randf_range(0.7, 1.35)
			s.frustum(0.27, 0.25, tall, 10, Vector3(0, 0.16, 0), STONE.lightened(0.12))
			s.frustum(0.25, 0.1, 0.16, 5, Vector3(0.03, 0.16 + tall, 0), STONE.lightened(0.05), Basis(Vector3.BACK, 0.3))
			for i in range(3):
				s.box(Vector3.ONE * rng.randf_range(0.1, 0.2), 0.03, Vector3(rng.randf_range(-0.34, 0.34), 0.06, 0.32), STONE, Basis(Vector3.UP, rng.randf()))
		"fountain":   # asciutta: bordo ottagonale, stelo e catino
			s.frustum(0.98, 0.98, 0.42, 8, Vector3.ZERO, STONE)
			s.frustum(0.86, 0.86, 0.02, 8, Vector3(0, 0.42, 0), STONE.darkened(0.55))
			for i in range(8):
				var b := Basis(Vector3.UP, TAU * i / 8.0)
				s.box(Vector3(0.78, 0.1, 0.16), 0.03, b * Vector3(0, 0.46, 0.86), STONE.lightened(0.14), b)
			s.frustum(0.16, 0.1, 0.7, 8, Vector3(0, 0.42, 0), STONE.lightened(0.08))
			s.frustum(0.12, 0.42, 0.14, 10, Vector3(0, 1.1, 0), STONE.lightened(0.1))
			s.frustum(0.36, 0.36, 0.02, 10, Vector3(0, 1.23, 0), STONE.darkened(0.5))
		"telescope":
			for i in range(3):
				var b := Basis(Vector3.UP, TAU * i / 3.0)
				s.box(Vector3(0.09, 1.15, 0.09), 0.02, b * Vector3(0, 0.55, 0.3), DARK, b * Basis(Vector3.RIGHT, -0.42))
			var aim := Basis(Vector3.RIGHT, 0.85)
			s.frustum(0.14, 0.2, 1.2, 10, Vector3(0, 1.0, -0.45), BRASS, aim)
			s.frustum(0.22, 0.22, 0.1, 10, Vector3(0, 1.0, -0.45) + aim * Vector3(0, 1.15, 0), BRASS.darkened(0.3), aim)
			s.frustum(0.08, 0.1, 0.3, 8, Vector3(0, 1.0, -0.45) + aim * Vector3(0, -0.28, 0), IRON, aim)
			g.frustum(0.17, 0.17, 0.02, 10, Vector3(0, 1.0, -0.45) + aim * Vector3(0, 1.26, 0), Color(0.65, 0.8, 1.0), aim)
		"globe":   # sfera armillare
			s.frustum(0.34, 0.2, 0.2, 8, Vector3.ZERO, WOOD)
			s.frustum(0.06, 0.06, 0.5, 6, Vector3(0, 0.2, 0), BRASS)
			s.frustum(0.12, 0.24, 0.2, 9, Vector3(0, 0.78, 0), Color(0.3, 0.42, 0.55))
			s.frustum(0.24, 0.12, 0.2, 9, Vector3(0, 0.98, 0), Color(0.36, 0.5, 0.42))
			for t: Vector3 in [Vector3(0.4, 0, 0), Vector3(1.3, 0.8, 0), Vector3(0.9, -0.7, 0.3)]:
				var ring := Basis.from_euler(t)
				for i in range(12):
					var b := ring * Basis(Vector3.UP, TAU * i / 12.0)
					s.box(Vector3(0.24, 0.05, 0.03), 0.0, Vector3(0, 0.98, 0) + b * Vector3(0, 0, 0.42), BRASS, b)
		"anvil":
			s.frustum(0.3, 0.26, 0.42, 9, Vector3.ZERO, WOOD)
			s.box(Vector3(0.24, 0.16, 0.24), 0.03, Vector3(0, 0.5, 0), IRON)
			s.box(Vector3(0.5, 0.16, 0.26), 0.04, Vector3(-0.02, 0.65, 0), IRON.lightened(0.1))
			s.frustum(0.12, 0.02, 0.24, 7, Vector3(0.22, 0.66, 0), IRON.lightened(0.1), Basis(Vector3.BACK, -PI * 0.5))
			s.box(Vector3(0.05, 0.05, 0.42), 0.01, Vector3(-0.1, 0.76, 0.05), WOOD, Basis(Vector3.UP, 0.6))
			s.box(Vector3(0.12, 0.1, 0.2), 0.02, Vector3(-0.2, 0.78, -0.1), IRON, Basis(Vector3.UP, 0.6))
		"minecart":
			for z: float in [-0.3, 0.3]:
				s.box(Vector3(1.9, 0.05, 0.07), 0.01, Vector3(0, 0.05, z), IRON)
			for i in range(5):
				s.box(Vector3(0.14, 0.05, 0.86), 0.01, Vector3(-0.8 + 0.4 * i, 0.02, 0), DARK)
			for x: float in [-0.35, 0.35]:
				for z: float in [-0.34, 0.27]:
					s.frustum(0.14, 0.14, 0.07, 9, Vector3(x, 0.2, z), IRON.lightened(0.15), Basis(Vector3.RIGHT, PI * 0.5))
			s.box(Vector3(1.05, 0.1, 0.6), 0.02, Vector3(0, 0.34, 0), IRON)
			for z: float in [-0.32, 0.32]:
				s.box(Vector3(1.2, 0.5, 0.06), 0.02, Vector3(0, 0.6, z), IRON, Basis(Vector3.RIGHT, signf(z) * 0.14))
			for x: float in [-0.56, 0.56]:
				s.box(Vector3(0.06, 0.5, 0.66), 0.02, Vector3(x, 0.6, 0), IRON.darkened(0.1))
			for i in range(5):
				s.shard(0.09, rng.randf_range(0.25, 0.42), Vector3(-0.36 + 0.18 * i, 0.62, rng.randf_range(-0.12, 0.12)), Color(0.95, 0.45, 0.8), Basis(Vector3(1, 0, 1).normalized(), rng.randf_range(-0.5, 0.5)))
		"support":   # puntello contro una parete
			for x: float in [-1.1, 1.1]:
				s.box(Vector3(0.24, 2.7, 0.24), 0.04, Vector3(x, 1.35, 0.14), WOOD)
				s.box(Vector3(0.14, 0.8, 0.14), 0.02, Vector3(x * 0.78, 2.3, 0.14), DARK, Basis(Vector3.BACK, 0.75 * signf(x)))
			s.box(Vector3(2.8, 0.26, 0.28), 0.04, Vector3(0, 2.78, 0.14), WOOD.lightened(0.06))
		"trellis":   # graticcio con rampicante, contro una parete
			for x: float in [-0.9, -0.3, 0.3, 0.9]:
				s.box(Vector3(0.07, 2.3, 0.06), 0.01, Vector3(x, 1.15, 0.08), WOOD)
			for y: float in [0.5, 1.15, 1.8]:
				s.box(Vector3(2.0, 0.06, 0.06), 0.01, Vector3(0, y, 0.11), WOOD)
			for i in range(22):
				var q := Vector3(rng.randf_range(-0.95, 0.95), rng.randf_range(0.1, 2.3), 0.16)
				s.frustum(0.13, 0.0, 0.2, 4, q, LEAF.lightened(rng.randf_range(0.0, 0.22)), Basis(Vector3.RIGHT, rng.randf_range(0.7, 2.2)) * Basis(Vector3.UP, rng.randf() * TAU))
				if i % 4 == 0:
					s.frustum(0.08, 0.03, 0.06, 5, q + Vector3(0, 0, 0.08), Color(0.95, 0.6, 0.75), Basis(Vector3.RIGHT, PI * 0.5))
		"easel":   # un cavalletto con una mappa iniziata
			for x: float in [-0.34, 0.34]:
				s.box(Vector3(0.06, 1.7, 0.06), 0.01, Vector3(x, 0.82, 0.02), WOOD, Basis(Vector3.BACK, x * 0.25) * Basis(Vector3.RIGHT, -0.12))
			s.box(Vector3(0.06, 1.6, 0.06), 0.01, Vector3(0, 0.78, -0.3), WOOD, Basis(Vector3.RIGHT, 0.25))
			var tilt := Basis(Vector3.RIGHT, -0.12)
			s.box(Vector3(1.0, 0.76, 0.04), 0.01, Vector3(0, 1.12, 0.06), PAPER, tilt)
			for i in range(5):
				s.box(Vector3(rng.randf_range(0.15, 0.5), 0.02, 0.01), 0.0, Vector3(rng.randf_range(-0.2, 0.2), 0.88 + 0.12 * i, 0.12 - 0.014 * i), Color(0.3, 0.3, 0.4), tilt * Basis(Vector3.BACK, PI * 0.5 * (i % 2)))


static func _house(s: RefCounted, g: RefCounted, w: float, h: float, d: float, c: Color, rng: RandomNumberGenerator) -> void:
	s.box(Vector3(w, 0.3, d), 0.02, Vector3(0, 0.15, 0), STONE)
	s.box(Vector3(w - 0.12, h, d - 0.12), 0.02, Vector3(0, h * 0.5, 0), c)
	for x: float in [-1.0, 1.0]:   # travi a vista
		for z: float in [-1.0, 1.0]:
			s.box(Vector3(0.14, h, 0.14), 0.02, Vector3(x * (w * 0.5 - 0.09), h * 0.5, z * (d * 0.5 - 0.09)), DARK)
	s.box(Vector3(w, 0.13, 0.08), 0.02, Vector3(0, h * 0.56, d * 0.5 - 0.05), DARK)
	# Tetto a due falde lungo x, con la gronda che sporge.
	var ry := h
	var rise := minf(1.0, d * 0.42)
	var e := 0.18
	var roof := Color(0.42, 0.22, 0.2).lerp(c, 0.2)
	var a := PackedVector3Array([Vector3(-w * 0.5 - e, ry, d * 0.5 + e), Vector3(w * 0.5 + e, ry, d * 0.5 + e), Vector3(w * 0.5 + e, ry + rise, 0), Vector3(-w * 0.5 - e, ry + rise, 0)])
	var b := PackedVector3Array([Vector3(-w * 0.5 - e, ry, -d * 0.5 - e), Vector3(w * 0.5 + e, ry, -d * 0.5 - e), Vector3(w * 0.5 + e, ry + rise, 0), Vector3(-w * 0.5 - e, ry + rise, 0)])
	var mid := Vector3(0, ry, 0)
	s.poly(a, mid, Transform3D.IDENTITY, roof)
	s.poly(b, mid, Transform3D.IDENTITY, roof.darkened(0.15))
	for x: float in [-1.0, 1.0]:
		s.poly(PackedVector3Array([Vector3(x * (w * 0.5 + e), ry, d * 0.5 + e), Vector3(x * (w * 0.5 + e), ry, -d * 0.5 - e), Vector3(x * (w * 0.5 + e), ry + rise, 0)]), mid, Transform3D.IDENTITY, c.darkened(0.1))
	var half := d * 0.5 + e
	var slope := atan2(rise, half)
	var run := Vector2(half, rise).length()
	s.matters = false
	for side: float in [-1.0, 1.0]:   # corsi di tegole accavallati, ognuno di una tinta appena diversa
		for i in range(4):
			var t := (i + 0.5) / 4.0
			var tone := roof.lightened(rng.randf_range(0.0, 0.09)) if side > 0.0 else roof.darkened(rng.randf_range(0.06, 0.16))
			var wide := w + e * 2.0 + 0.06
			var count := maxi(4, roundi(wide / 0.34))
			var tw := wide / count
			for j in range(count + i % 2):   # tegole tonde, sfalsate di mezza a ogni corso
				var x0 := maxf(-wide * 0.5, -wide * 0.5 + tw * (j - 0.5 * (i % 2)))
				var x1 := minf(wide * 0.5, -wide * 0.5 + tw * (j + 1 - 0.5 * (i % 2)))
				s.box(Vector3(x1 - x0 - 0.012, 0.085, run / 4.0 + 0.08), 0.034, Vector3((x0 + x1) * 0.5, ry + rise * t + 0.05, side * half * (1.0 - t)),
					tone.lightened(rng.randf_range(0.0, 0.07)) if rng.randf() < 0.6 else tone.darkened(rng.randf_range(0.0, 0.08)), Basis(Vector3.RIGHT, side * (slope + 0.07 + rng.randf_range(-0.02, 0.02))))
	s.matters = true
	s.box(Vector3(w + e * 2.0, 0.14, 0.2), 0.05, Vector3(0, ry + rise + 0.07, 0), DARK)
	s.box(Vector3(0.36, 0.8, 0.36), 0.04, Vector3(w * 0.28, ry + rise * 0.8, -d * 0.14), STONE)
	# Porta e finestre: davanti e sul fianco che la camera vede.
	var door := -w * 0.5 + 0.62 if rng.randf() < 0.5 else w * 0.5 - 0.62
	s.box(Vector3(0.74, 1.36, 0.1), 0.03, Vector3(door, 0.7, d * 0.5 - 0.03), DARK)
	s.planks = true
	s.box(Vector3(0.6, 1.24, 0.1), 0.02, Vector3(door, 0.64, d * 0.5), WOOD.lerp(c, 0.1))
	s.planks = false
	s.frustum(0.03, 0.03, 0.06, 5, Vector3(door + 0.2, 0.62, d * 0.5 + 0.04), BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	var win := func(x: float, y: float) -> void:
		s.box(Vector3(0.56, 0.6, 0.08), 0.02, Vector3(x, y, d * 0.5 - 0.02), DARK)
		g.box(Vector3(0.44, 0.48, 0.06), 0.01, Vector3(x, y, d * 0.5 + 0.005), Color(1.0, 0.8, 0.45))
		s.box(Vector3(0.04, 0.48, 0.03), 0.0, Vector3(x, y, d * 0.5 + 0.045), DARK)
		s.box(Vector3(0.6, 0.07, 0.16), 0.02, Vector3(x, y - 0.34, d * 0.5 + 0.04), WOOD)
	var n := maxi(1, int((w - 1.3) / 0.95))
	for i in range(n):
		win.call((-1.0 if door > 0.0 else 1.0) * (w * 0.5 - 0.5 - 0.95 * i), 0.92)
	for i in range(maxi(1, int(w / 1.3))):
		win.call(-w * 0.5 + w * (i + 0.5) / maxi(1, int(w / 1.3)), h * 0.78)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.08, 0.6, 0.56), 0.02, Vector3(x * (w * 0.5 - 0.04), h * 0.7, 0), DARK)
		g.box(Vector3(0.06, 0.48, 0.44), 0.01, Vector3(x * (w * 0.5 - 0.01), h * 0.7, 0), Color(1.0, 0.8, 0.45))


static func _barrel(s: RefCounted, p: Vector3, rng: RandomNumberGenerator) -> void:
	var c := WOOD.lightened(rng.randf_range(0.0, 0.12))
	s.stave = 0.13
	s.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.19, 0.0), Vector2(0.205, 0.03), Vector2(0.245, 0.2), Vector2(0.256, 0.35), Vector2(0.245, 0.5), Vector2(0.208, 0.67), Vector2(0.2, 0.7), Vector2(0.178, 0.7), Vector2(0.172, 0.645)]), 14, p, c.darkened(0.12), c.lightened(0.04), Basis(Vector3.UP, rng.randf() * TAU))
	s.stave = 0.0
	s.frustum(0.175, 0.175, 0.02, 14, p + Vector3(0, 0.63, 0), c.darkened(0.22))
	s.blob(0.03, p + Vector3(0.05, 0.655, 0.02), DARK, DARK, 0.6, 0.0, 0, 7)
	for q: Vector2 in [Vector2(0.11, 0.232), Vector2(0.26, 0.256), Vector2(0.45, 0.255), Vector2(0.59, 0.232)]:
		s.lathe(PackedVector2Array([Vector2(q.y - 0.02, q.x - 0.026), Vector2(q.y + 0.008, q.x - 0.024), Vector2(q.y + 0.008, q.x + 0.024), Vector2(q.y - 0.02, q.x + 0.026)]), 16, p, IRON, IRON.lightened(0.1))


static func _crate(s: RefCounted, p: Vector3, a: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
	var c := WOOD.lightened(rng.randf_range(0.06, 0.16))
	s.planks = true
	s.box(Vector3(a * 0.92, a * 0.92, a * 0.92), 0.01, p + Vector3(0, a * 0.5, 0), c, b)
	s.planks = false
	var rim := DARK.lerp(WOOD, 0.45)
	for y: float in [0.06, 0.94]:   # il telaio sporge: cornici, montanti e una traversa storta per faccia
		for k: float in [-1.0, 1.0]:
			s.box(Vector3(a, a * 0.12, a * 0.1), a * 0.03, p + b * Vector3(0, a * y, k * a * 0.455), rim, b)
			s.box(Vector3(a * 0.1, a * 0.118, a * 0.86), a * 0.03, p + b * Vector3(k * a * 0.455, a * y, 0), rim, b)
	for kx: float in [-1.0, 1.0]:
		for kz: float in [-1.0, 1.0]:
			s.box(Vector3(a * 0.13, a * 0.8, a * 0.13), a * 0.03, p + b * Vector3(kx * a * 0.44, a * 0.5, kz * a * 0.44), rim.lightened(0.05), b)
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	s.box(Vector3(a * 0.95, a * 0.1, a * 0.04), a * 0.014, p + b * Vector3(0, a * 0.5, a * 0.475), rim.lightened(0.08), b * Basis(Vector3.BACK, 0.72 * turn))
	s.box(Vector3(a * 0.04, a * 0.1, a * 0.95), a * 0.014, p + b * Vector3(a * 0.475, a * 0.5, 0), rim.lightened(0.08), b * Basis(Vector3.RIGHT, 0.72 * turn))


static func _sack(s: RefCounted, p: Vector3, rng: RandomNumberGenerator) -> void:
	var c := Color(0.62, 0.52, 0.36).lightened(rng.randf_range(0.0, 0.12))
	var lean := Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12))
	s.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.225, 0.07), Vector2(0.22, 0.2), Vector2(0.14, 0.31), Vector2(0.055, 0.355), Vector2(0.06, 0.375), Vector2(0.1, 0.43), Vector2(0.0, 0.41)]), 13, p, c.darkened(0.22), c, lean, 0.05, rng.randi() % 90)
	s.lathe(PackedVector2Array([Vector2(0.05, 0.345), Vector2(0.072, 0.355), Vector2(0.072, 0.37), Vector2(0.05, 0.38)]), 9, p, DARK, DARK, lean)


## Ruota dentata rivolta verso +z.
static func _gear(s: RefCounted, p: Vector3, r: float, c: Color) -> void:
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	s.frustum(r * 0.82, r * 0.82, 0.09, 12, p, c, face)
	s.frustum(r * 0.22, r * 0.22, 0.15, 7, p, c.darkened(0.4), face)
	for i in range(8):
		var b := Basis(Vector3.BACK, TAU * i / 8.0)
		s.box(Vector3(r * 0.26, r * 0.28, 0.08), 0.01, p + b * Vector3(0, r * 0.9, 0) + Vector3(0, 0, 0.045), c, b)
