extends RefCounted
## I timbri: ricompense che cambiano il modo di giocare, non i numeri. Se ne porta addosso qualcuno per volta e si cambiano
## quando si vuole dal menu di pausa. Non si salvano: quali si possiedono si ricava dai forzieri aperti e dai tesori scavati
## (cosi' valgono anche per le partite cominciate prima). Si salvano solo quelli portati addosso.

## [id, nome, cosa fa, da dove viene: "chest:<id>" o "treasure:<id>", colore]
const ALL := [
	["echo", "Eco", "Il terzo colpo della catena lancia avanti una mezzaluna d'inchiostro.", "chest:heart", Color(0.6, 0.95, 1.0)],
	["sip", "Sorso svelto", "Bevi in metà tempo, e senza rallentare.", "chest:flask", Color(0.5, 1.0, 0.7)],
	["trail", "Inchiostro fresco", "Rotolando lasci pozze d'inchiostro che feriscono chi ci passa.", "chest:seedpod", Color(0.45, 0.4, 0.85)],
	["patience", "Pazienza", "Il colpo caricato è pronto in metà tempo.", "chest:vein", Color(1.0, 0.85, 0.45)],
	["seeker", "Bussola storta", "Un rintocco ti avverte quando sei vicino a qualcosa che non hai ancora trovato.", "chest:cache", Color(1.0, 0.7, 0.4)],
	["wave", "Onda", "Una parata riuscita spinge via e stordisce chi hai intorno.", "chest:edge", Color(0.45, 0.8, 1.0)],
	["light", "Piede leggero", "La schivata perfetta perdona molto di più.", "chest:city_spring", Color(0.75, 0.6, 1.0)],
	["stubborn", "Testardo", "Una volta per riposo, il colpo che ti abbatterebbe ti lascia un cuore.", "chest:city_folio", Color(1.0, 0.5, 0.45)],
	["glass", "Vetro", "Ogni tuo colpo fa un danno in più. Ogni colpo che prendi, anche.", "chest:isle_pearl", Color(0.95, 0.95, 1.0)],
	["thirst", "Linfa", "Tre nemici battuti senza farti colpire ti rendono un cuore.", "chest:isle_acorn", Color(0.6, 1.0, 0.45)],
	["fuse", "Miccia corta", "La schivata perfetta lascia al tuo posto uno scoppio che ferisce solo loro.", "treasure:court", Color(1.0, 0.6, 0.3)],
	["dance", "Passo doppio", "L'affondo che esce dal rotolo fa il doppio del danno.", "treasure:city", Color(1.0, 0.55, 0.8)],
]
const BASE_SLOTS := 2


static func find(id: String) -> Array:
	for s: Array in ALL:
		if s[0] == id:
			return s
	return []


static func owned(chests: Array, dug: Array) -> Array[String]:
	var out: Array[String] = []
	for s: Array in ALL:
		var from := str(s[3]).split(":")
		if from[1] in (chests if from[0] == "chest" else dug):
			out.append(s[0])
	return out


## Quello che un forziere (o un tesoro) da' oltre al resto; vuoto se niente.
static func given_by(source: String) -> Array:
	for s: Array in ALL:
		if s[3] == source:
			return s
	return []


## Due posti all'inizio, uno in piu' alla fine di ogni atto.
static func slots(keys: Array) -> int:
	return BASE_SLOTS + (1 if "core" in keys else 0) + (1 if "atlas" in keys else 0)
