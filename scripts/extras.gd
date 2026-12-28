extends RefCounted
## Cose da giocare sparse nel mondo: barili, agguati di carta e tesori disegnati sui ritagli di mappa.
## Sono tutte facoltative e non bloccano mai il passaggio (tests/extras_test.gd controlla che ci si arrivi).

## Barili di polvere (barrel.gd): x, y, z.
const BARRELS := [
	Vector3(3.5, 0.05, 2.5), Vector3(-2.0, 0.05, -31.0), Vector3(6.5, 0.05, -28.0), Vector3(-12.5, 0.05, 4.0), Vector3(17.5, 0.05, 4.5),
	Vector3(-20.0, 0.05, -29.0), Vector3(-16.0, 0.05, -29.0), Vector3(17.5, 0.05, -31.5), Vector3(22.0, 0.05, -36.0), Vector3(13.0, 0.05, -13.5),
	Vector3(-8.0, 0.05, 30.5), Vector3(-17.0, 0.05, 45.5), Vector3(17.0, 0.05, 45.0), Vector3(-6.0, 0.05, 66.5), Vector3(4.5, 0.05, 54.0),
	Vector3(9.5, 0.05, 54.0), Vector3(17.0, 0.05, 70.0), Vector3(21.5, 0.05, 82.5),
	Vector3(-17.5, 0.05, 159.0), Vector3(18.0, 0.05, 194.5), Vector3(-21.0, 0.05, 210.0), Vector3(16.5, 0.05, 221.5),
]

## Agguati: questi nemici aspettano a terra, piegati come fogli. Il primo che si sveglia sveglia gli altri del suo gruppo.
## [gruppo, tipo, x, z]
const AMBUSHES := [
	["cisterna", "skitter", -16.0, -1.5], ["cisterna", "guardian", -15.5, 1.5],
	["osservatorio", "skitter", -26.0, -26.0], ["osservatorio", "skitter", -11.5, -32.0], ["osservatorio", "skitter", -21.5, -32.5],
	["serra", "skitter", 15.5, 2.5], ["serra", "skitter", 20.5, 8.0],
	["chiuse", "skitter", -16.5, 33.5], ["chiuse", "skitter", -17.8, 31.6],
	["lanternai", "skitter", 20.0, 48.0],
	["relitti", "drowned", 17.0, 190.4], ["relitti", "drowned", 22.4, 195.2],
	["saline", "crab", -24.4, 209.0], ["saline", "crab", -18.6, 212.4],
]

## Tesori. Il ritaglio si raccoglie in `scrap`, il tesoro sta in `at`; `turn` = di quanti quarti e' girato il disegno.
## Il premio puo' essere un timbro (stamps.gd, "treasure:<id>") e/o un bonus come quelli dei forzieri.
const TREASURES := [
	{"id": "court", "scrap": Vector3(-2.0, 0.05, -23.5), "at": Vector3(-6.5, 0.05, -3.5), "turn": 1, "bonus": {}, "text": ""},
	{"id": "city", "scrap": Vector3(-12.5, 0.05, 44.5), "at": Vector3(16.0, 0.05, 30.5), "turn": 2, "bonus": {}, "text": ""},
	{"id": "folio", "scrap": Vector3(4.0, 0.05, 81.5), "at": Vector3(-20.0, 0.05, -16.5), "turn": 3, "bonus": {"max_hp": 1}, "text": "Un cuore sepolto così bene che nessuno lo rimpiangeva: salute massima +1."},
	{"id": "sea", "scrap": Vector3(7.0, 0.05, 172.0), "at": Vector3(-17.0, 0.05, 194.5), "turn": 1, "bonus": {"max_stamina": 30}, "scarf": true, "text": "Una sciarpa d'oro, piegata nel sale: stamina massima +30.\nTi sta bene."},
]
const CLIP := 7.0   ## metri di mappa attorno al tesoro che si vedono sul ritaglio


static func treasure(id: String) -> Dictionary:
	for t: Dictionary in TREASURES:
		if t["id"] == id:
			return t
	return {}
