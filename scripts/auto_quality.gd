extends Node
## Qualita' "Automatica": abbassa la risoluzione del 3D quando la GPU non ce la fa e la rialza quando torna veloce.
## Guarda il tempo della GPU, non gli fps: col limite a 60 un gioco fluido non direbbe quanto margine resta.
## (Le schede integrate cambiano velocita' da sole: la stessa scena puo' costare 7 o 20 ms.)

const Settings := preload("res://scripts/settings.gd")
const STEPS := [1.0, 0.86, 0.74, 0.62]
const TOO_SLOW := 14.5        ## ms: oltre, i 60 fps sono a rischio
const ROOM := 11.0            ## ms previsti al gradino superiore: sotto, si puo' risalire
const DOWN_AFTER := 0.8       ## secondi di fila prima di scendere
const UP_AFTER := 5.0         ## e prima di risalire (piu' prudente: niente va e vieni)

var step := 0
var _slow := 0.0
var _fast := 0.0
var _avg := 0.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	if str(Settings.get_value("quality")) != "auto":
		return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if ms > 0.0 and feed(ms, minf(delta, 0.1)):
		get_viewport().scaling_3d_scale = STEPS[step]


## Un fotogramma da `ms`. Ritorna true se la risoluzione va cambiata. (Logica separata dal motore: la prova un test.)
func feed(ms: float, delta: float) -> bool:
	_avg = ms if _avg <= 0.0 else lerpf(_avg, ms, 1.0 - exp(-delta * 6.0))
	# Circa due terzi del costo sono proporzionali ai pixel (misurato: scala 0,8 = 76%, 0,62 = 58%).
	var up_cost := _avg
	if step > 0:
		up_cost = _avg * _cost(STEPS[step - 1]) / _cost(STEPS[step])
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


## Costo relativo del fotogramma a una certa scala.
static func _cost(scale: float) -> float:
	return 0.32 + 0.68 * scale * scale
