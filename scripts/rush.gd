extends CanvasLayer
## La sfida dei guardiani: li si affronta nelle loro stanze, uno solo o tutti e dodici in fila, col cronometro.
## Il menu riempie `requested` e apre il gioco; Main, se lo trova pieno, prepara il mondo senza partita salvata.
## Chi cade ricomincia lo stesso duello: il tempo corre, e le cadute si contano.

const Profile := preload("res://scripts/profile.gd")
const Lang := preload("res://scripts/lang.gd")
const LEASH := 17.0
const START_DIST := [7.0, 6.0, 8.0, 5.0]
const LOADOUT := {"max_hp": 10, "max_stamina": 180.0, "max_flasks": 4, "max_bombs": 4}

static var requested: Array = []   ## i guardiani da affrontare, nell'ordine (vuoto = partita normale)

var game: Node3D
var foes: Array = []
var index := -1
var time := 0.0
var falls := 0
var running := false
var _foe: CharacterBody3D
var _start := Vector3.ZERO
var _clock: Label
var _duel := 0.0


func setup(host: Node3D, list: Array) -> void:
	game = host
	foes = list.filter(func(k: Variant) -> bool: return game.boss_of(str(k)) != null)
	_clock = Label.new()
	_clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_clock.offset_left = -300.0
	_clock.offset_right = -18.0
	_clock.offset_top = 12.0
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.add_theme_font_size_override("font_size", 20)
	_clock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_clock.add_theme_constant_override("outline_size", 8)
	add_child(_clock)
	var own: Array = []
	for b: CharacterBody3D in game._bosses:
		own.append(b.grants if b.grants != "" else b.group)
	for k: String in game._known_keys():
		if k not in own:
			game.grant_key(k, true)
	for e: CharacterBody3D in game.enemies:
		e.vanish()
		e.set_physics_process(false)
	for n: Node in get_tree().get_nodes_in_group("interactables"):
		n.set("enabled", false)
	var p: CharacterBody3D = game.player
	for f: String in LOADOUT:
		p.set(f, LOADOUT[f])
	p.heal_full()
	next()


## Il prossimo duello (o la fine).
func next() -> void:
	index += 1
	if index >= foes.size():
		_finish()
		return
	if _foe != null:
		_foe.set_physics_process(false)
	_foe = game.boss_of(foes[index])
	_foe.set_physics_process(true)
	_duel = 0.0
	place()
	running = true
	game.hud.show_zone(Lang.t(game.BOSS_NAMES[foes[index]]))


## Rimette tutti e due al loro posto (inizio del duello, o dopo una caduta).
func place() -> void:
	game.restore_floor()
	_foe.reset()
	for s: Node in get_tree().get_nodes_in_group("projectiles"):
		s.queue_free()
	_start = find_start(_foe)
	game.checkpoint_pos = _start
	game.player.teleport_to(_start)
	game._snap_camera()


func won() -> void:
	if not running:
		return
	running = false
	if foes.size() > 1:
		Profile.record_time(foes[index], _duel)
	var p: CharacterBody3D = game.player
	if index + 1 < foes.size():
		await get_tree().create_timer(3.0).timeout
		await game.hud.fade(1.0, 0.5)
		if p.is_dead():
			p.revive(_start)
		p.hp = mini(p.max_hp, p.hp + 3)
		p.flasks = mini(p.max_flasks, p.flasks + 1)
		p.bombs = p.max_bombs
		p.stats_changed.emit()
		next()
		await game.hud.fade(0.0, 0.5)
	else:
		await get_tree().create_timer(3.5).timeout
		await game.hud.fade(1.0, 1.0)
		next()


func _finish() -> void:
	running = false
	var all := foes.size() == Profile.BOSSES.size()
	var id: String = "all" if all else foes[0]
	var best: bool = Profile.record_time(id, time)
	if all:
		var fresh: Array = []
		if Profile.unlock("rush"):
			fresh.append("rush")
		if falls == 0 and Profile.unlock("rush_clean"):
			fresh.append("rush_clean")
		game.hud.show_trophies(fresh)
	_clock.visible = false
	game.finish_rush(result(id, best))


func result(id: String, best: bool) -> String:
	var head := Lang.t("DODICI SU DODICI") if id == "all" else Lang.t(game.BOSS_NAMES[id])
	var line := Lang.t("Tempo %s   ·   Cadute %d") % [game.format_time(time), falls]
	var rec := Lang.t("Nuovo record!") if best else Lang.t("Il migliore: %s") % game.format_time(float(Profile.open()["times"].get(id, time)))
	return head + "\n\n" + line + "\n" + rec + "\n\n" + Lang.t("[ premi un tasto ]")


func _process(delta: float) -> void:
	if not running:
		return
	var p: CharacterBody3D = game.player
	if not game._dying:
		time += delta
		_duel += delta
	_clock.text = "%s\n%d/%d" % [game.format_time(time), index + 1, foes.size()] if foes.size() > 1 else str(game.format_time(time))
	var off := Vector2(p.global_position.x - _foe.spawn_position.x, p.global_position.z - _foe.spawn_position.z)
	if off.length() > LEASH and not p.is_dead():
		p.teleport_to(_start)
		game._snap_camera()
		game.hud.toast("Da qui non si esce: prima il duello.", 2.0)


## Un punto libero davanti al guardiano: pavimento sotto i piedi, spazio attorno e niente muri in mezzo.
func find_start(foe: CharacterBody3D) -> Vector3:
	var space := foe.get_world_3d().direct_space_state
	var home: Vector3 = foe.spawn_position
	var skip: Array[RID] = [foe.get_rid(), game.player.get_rid()]
	var body := CapsuleShape3D.new()
	body.radius = 0.5
	body.height = 1.4
	for d: float in START_DIST:
		for i in range(16):
			# prima da sud (verso la camera), poi allargandosi ai due lati
			var a := PI * 0.5 + (PI / 8.0) * float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)
			var at := home + Vector3(cos(a) * d, 0, sin(a) * d)
			var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, -0.6, 0))
			down.exclude = skip
			var floor_hit := space.intersect_ray(down)
			if floor_hit.is_empty() or absf(float(floor_hit["position"].y) - (home.y - 0.05)) > 0.2:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.95, 0))
			q.exclude = skip
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var see := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), home + Vector3(0, 0.5, 0))
			see.exclude = skip
			if space.intersect_ray(see).is_empty() and _floor_between(space, at, home, skip):
				return at + Vector3(0, 0.05, 0)
	return home + Vector3(0, 0.05, 4.0)


func _floor_between(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, skip: Array[RID]) -> bool:
	for i in range(1, 8):
		var p := a.lerp(b, i / 8.0)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -0.6, 0))
		q.exclude = skip
		if space.intersect_ray(q).is_empty():
			return false
	return true
