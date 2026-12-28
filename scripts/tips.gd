extends RefCounted
## Suggerimenti discreti, mostrati una volta sola nel momento in cui servono (niente tutorial a muro di testo).
## Non interrompono un messaggio gia' in corso; quelli visti si salvano nel file di salvataggio.

const Bindings := preload("res://scripts/bindings.gd")
const Lang := preload("res://scripts/lang.gd")

const TIPS := {
	"dodge": {"text": "Un nemico si sta caricando: rotola di lato ({roll}) prima che colpisca.\nIl rotolo ti rende invulnerabile per un attimo.", "secs": 5.0},
	"armor": {"text": "Il bruto ha la corazza: i tuoi colpi non lo fermano mentre carica.\nSchiva e colpiscilo quando recupera, oppure tieni premuto {attack}: il colpo caricato la rompe.", "secs": 5.5},
	"heal": {"text": "Ti resta un cuore. Usa {heal} per bere una fiaschetta e curarti:\nci vuole un attimo, meglio farlo lontano dai nemici.", "secs": 5.5},
	"guard": {"text": "Lo scudo ferma i colpi da davanti: aggiralo, colpisci mentre recupera,\noppure tieni premuto {attack} e sfondalo.", "secs": 5.5},
	"mender": {"text": "Quello piccolo ripara gli altri: conviene fermarlo per primo.\nIl rampino lo trascina fin da te.", "secs": 5.0},
	"scribe": {"text": "Lo Scriba scrive in linea retta: scansati di lato.\nSe gli arrivi addosso si riscrive più in là, ma poi per un po' non può più farlo.", "secs": 5.5},
	"jelly": {"text": "Quando la Medusa si accende non toccarla: scotta.\nAspetta che si spenga, o colpiscila col colpo caricato.", "secs": 5.0},
	"decoy": {"text": "La Sagoma resta dove la lasci e i nemici inseguono lei. Si strappa presto.\nE pesa quanto te, se serve qualcuno che stia fermo in un posto.", "secs": 6.5},
	"parry": {"text": "{parry} para i colpi, se premi un attimo prima che arrivino:\nil nemico resta stordito. Vale anche per i proiettili.", "secs": 6.0},
	"combo": {"text": "Tre colpi di fila: il terzo è largo e fa il doppio.\nPremendo {attack} mentre rotoli, invece, esci con un affondo.", "secs": 6.0},
	"riposte": {"text": "È rimasto scoperto! Premi subito {attack}: gli salti addosso e colpisci forte.", "secs": 4.5},
	"perfect": {"text": "Schivata perfetta: fiato recuperato, e il prossimo colpo fa più male.\nRiesce se rotoli proprio mentre il colpo arriva.", "secs": 6.0},
	"barrel": {"text": "Un barile di polvere. Un colpo di spada lo fa rotolare fino al primo che trova.\nTieniti lontano dallo scoppio.", "secs": 5.5},
	"map": {"text": "Usa {map} per aprire la mappa: si disegna da sola mentre esplori.\n{notebook} apre il taccuino con le pagine trovate.", "secs": 6.0},
}

## Nomi dei comandi per dispositivo (l'ultimo usato): tastiera, pad, touch.
const LABELS := {
	"kb": {"attack": "J", "parry": "K", "roll": "Spazio", "heal": "Q", "map": "M", "notebook": "Tab"},
	"pad": {"attack": "X", "parry": "LB", "roll": "B", "heal": "RB", "map": "Back", "notebook": "Y"},
	"touch": {"attack": "il pulsante Colpo", "parry": "Il pulsante Para", "roll": "il pulsante di rotolo", "heal": "il pulsante della fiaschetta", "map": "il pulsante della mappa", "notebook": "Il pulsante del taccuino"},
}

## Azione di gioco dietro ogni nome (per leggere i tasti scelti dal giocatore).
const ACTION_OF := {"attack": "attack", "parry": "parry", "roll": "roll", "heal": "heal", "map": "toggle_map", "notebook": "toggle_notebook"}

## "kb" | "pad" | "touch": l'ultimo dispositivo usato (su mobile sempre touch).
var device := "kb"


## Da chiamare con ogni evento di input: tiene traccia del dispositivo in uso.
func note_event(event: InputEvent) -> void:
	if device == "touch":
		return   # con i controlli a schermo il mouse emulato dal tocco non e' una tastiera
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		device = "pad"
	elif event is InputEventKey or event is InputEventMouseButton:
		device = "kb"


## Il testo con i nomi dei comandi del dispositivo in uso.
func text_for(id: String) -> String:
	var t := Lang.t(str(TIPS[id]["text"]))
	var labels: Dictionary = LABELS[device]
	for k: String in labels.keys():
		var shown := Lang.t(str(labels[k]))
		if device == "kb" and ACTION_OF.has(k):
			var live := Bindings.current_label(str(ACTION_OF[k]))   # i tasti scelti dal giocatore
			if live != "":
				shown = live
		t = t.replace("{" + k + "}", shown)
	return t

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
	hud.toast(text_for(id), float(TIPS[id]["secs"]))
	return true


## Da chiamare qualche volta al secondo. `player` e `enemies` sono quelli del gioco.
func update(hud: Node, player: Node, enemies: Array, now: float) -> void:
	if hud.toast_active() or bool(player.call("is_dead")):
		return
	var ppos: Vector3 = (player as Node3D).global_position
	if int(player.get("parries")) > 0 and float(player.get("_riposte_t")) > 0.0 and show_once("riposte", hud):
		return
	if int(player.get("perfects")) > 0 and show_once("perfect", hud):
		return
	for b: Node3D in player.get_tree().get_nodes_in_group("barrels"):
		if bool(b.get("live")) and b.global_position.distance_to(ppos) < 3.0 and show_once("barrel", hud):
			return
	if now >= 45.0 and int(player.get("finishers")) == 0 and show_once("combo", hud):
		return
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
		if bool((e.get("_cfg") as Dictionary).get("guard", false)) and d < 5.0 and show_once("guard", hud):
			return
		if str(e.get("kind")) == "mender" and int(e.get("state")) != int(e.State.IDLE) and show_once("mender", hud):
			return
		if str(e.get("kind")) in ["scribe", "jelly"] and int(e.get("state")) != int(e.State.IDLE) and show_once(str(e.get("kind")), hud):
			return
		if windup and show_once("dodge", hud):
			return
	if int(player.get("hp")) <= 1 and int(player.get("max_hp")) > 1 and int(player.get("flasks")) > 0 and show_once("heal", hud):
		return
	if str(player.call("current_tool")) == "decoy" and show_once("decoy", hud):
		return
	# La mappa: dopo un po' di esplorazione, una volta sola.
	if now >= 90.0 and show_once("map", hud):
		return
	if now >= 180.0 and show_once("parry", hud):
		return
