extends Node
## Qualita' "Automatica": abbassa la risoluzione del 3D quando la GPU non ce la fa e la rialza quando torna veloce.
## Guarda il tempo della GPU, non gli fps: col limite a 60 un gioco fluido non direbbe quanto margine resta.
## Agli ultimi gradini, e con la qualita' "Minima", spegne anche ombre e luci puntiformi: misurato, resta un terzo del costo.
## (Le schede integrate cambiano velocita' da sole: la stessa scena puo' costare 7 o 20 ms.)

const Settings := preload("res://scripts/settings.gd")
const STEPS := [1.0, 0.86, 0.74, 0.62, 0.62, 0.5]
const LEAN_FROM := 4          ## da questo gradino in giu' niente ombre ne' luci puntiformi
const LEAN_COST := 0.62       ## quanto costa il fotogramma senza (misurato: 60-63%)
const TOO_SLOW := 14.5        ## ms: oltre, i 60 fps sono a rischio
const ROOM := 11.0            ## ms previsti al gradino superiore: sotto, si puo' risalire
const DOWN_AFTER := 0.8       ## secondi di fila prima di scendere
const UP_AFTER := 5.0         ## e prima di risalire (piu' prudente: niente va e vieni)

var step := 0
var lean := false
var ultra := false
var _slow := 0.0
var _fast := 0.0
var _avg := 0.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	var quality := str(Settings.get_value("quality"))
	set_lean(quality == "min" or (quality == "auto" and step >= LEAN_FROM))
	set_ultra(quality == "ultra")
	if quality != "auto":
		return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if ms > 0.0 and feed(ms, minf(delta, 0.1)):
		get_viewport().scaling_3d_scale = STEPS[step]


## Senza ombre e senza luci puntiformi (il bagliore dei materiali resta: si legge ancora cio' che e' acceso).
func set_lean(on: bool) -> void:
	if on == lean or get_parent() == null:
		return
	lean = on
	var depth: Variant = get_parent().get("depth")
	if depth is Node3D:
		(depth as Node3D).call("set_lean", on)
	for l: Node in get_parent().find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			(l as DirectionalLight3D).shadow_enabled = not on
		else:
			(l as Light3D).light_cull_mask = 0 if on else 0xFFFFF


## Per schede video dedicate: le ombre arrivano fin dove arriva lo sguardo (il resto di "Ultra" sta in settings.gd).
## (La sfocatura di profondita' e' stata provata: con il renderer mobile appanna anche il robot.)
func set_ultra(on: bool) -> void:
	if on == ultra or get_parent() == null:
		return
	ultra = on
	for l: Node in get_parent().find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).directional_shadow_max_distance = 44.0 if on else 32.0


## Un fotogramma da `ms`. Ritorna true se la risoluzione va cambiata. (Logica separata dal motore: la prova un test.)
func feed(ms: float, delta: float) -> bool:
	_avg = ms if _avg <= 0.0 else lerpf(_avg, ms, 1.0 - exp(-delta * 6.0))
	# Circa due terzi del costo sono proporzionali ai pixel (misurato: scala 0,8 = 76%, 0,62 = 58%).
	var up_cost := _avg
	if step > 0:
		up_cost = _avg * cost_at(step - 1) / cost_at(step)
	_slow = _slow + delta if _avg > TOO_SLOW else 0.0
	_fast = _fast + delta if step > 0 and up_cost < ROOM else 0.0
	if _slow >= DOWN_AFTER and step < STEPS.size() - 1:
		step += 1
	elif _fast >= UP_AFTER:
		step -= 1
	else:
		return false
	_slow = 0.0
	_fast = 0.0
	_avg = 0.0
	return true


static func cost_at(i: int) -> float:
	return _cost(STEPS[i]) * (LEAN_COST if i >= LEAN_FROM else 1.0)


## Costo relativo del fotogramma a una certa scala.
static func _cost(scale: float) -> float:
	return 0.32 + 0.68 * scale * scale
