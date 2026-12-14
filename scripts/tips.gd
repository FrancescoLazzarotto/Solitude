extends RefCounted
## Suggerimenti discreti, mostrati una volta sola nel momento in cui servono (niente tutorial a muro di testo).
## Non interrompono un messaggio gia' in corso; quelli visti si salvano nel file di salvataggio.

const TIPS := {
	"dodge": {"text": "Un nemico si sta caricando: rotola di lato (Spazio) prima che colpisca.\nIl rotolo ti rende invulnerabile per un attimo.", "secs": 5.0},
	"armor": {"text": "Il bruto ha la corazza: i tuoi colpi non lo fermano mentre carica.\nSchiva, poi colpiscilo quando recupera.", "secs": 5.5},
	"heal": {"text": "Ti resta un cuore. Premi Q per bere una fiaschetta e curarti:\nci vuole un attimo, meglio farlo lontano dai nemici.", "secs": 5.5},
	"map": {"text": "Premi M per aprire la mappa: si disegna da sola mentre esplori.\nTab apre il taccuino con le pagine trovate.", "secs": 6.0},
}

var seen: Array[String] = []


func has_seen(id: String) -> bool:
	return id in seen


## Id sconosciuti o di tipo sbagliato (file modificato a mano) vengono scartati.
func deserialize(v: Variant) -> void:
	seen = []
	if not (v is Array):
		return
	for x: Variant in v:
		if x is String and TIPS.has(x) and x not in seen:
			seen.append(x)


func serialize() -> Array:
	return seen.duplicate()


## Mostra il suggerimento se non l'hai gia' visto e se non c'e' un altro messaggio a schermo. Ritorna true se l'ha mostrato.
func show_once(id: String, hud: Node) -> bool:
	if not TIPS.has(id) or id in seen or hud.toast_active():
		return false
	seen.append(id)
	hud.toast(str(TIPS[id]["text"]), float(TIPS[id]["secs"]))
	return true


## Da chiamare qualche volta al secondo. `player` e `enemies` sono quelli del gioco.
func update(hud: Node, player: Node, enemies: Array, now: float) -> void:
	if hud.toast_active() or bool(player.call("is_dead")):
		return
	var ppos: Vector3 = (player as Node3D).global_position
	for e: Node3D in enemies:
		if not bool(e.get("alive")):
			continue
		var d := e.global_position.distance_to(ppos)
		if d > 7.5:
			continue
		var windup: bool = int(e.get("state")) == int(e.State.WINDUP)
		var armored: bool = bool((e.get("_cfg") as Dictionary).get("armor", false))
		if armored and int(e.get("state")) != int(e.State.IDLE) and show_once("armor", hud):
			return
		if windup and show_once("dodge", hud):
			return
	if int(player.get("hp")) <= 1 and int(player.get("max_hp")) > 1 and int(player.get("flasks")) > 0 and show_once("heal", hud):
		return
	# La mappa: dopo un po' di esplorazione, una volta sola.
	if now >= 90.0 and show_once("map", hud):
		return
