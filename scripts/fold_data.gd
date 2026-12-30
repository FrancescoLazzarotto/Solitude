extends RefCounted
## I Fogli: luoghi di carta fatti a strisce. Piegandone una (tasto mappa) le due vicine si toccano davvero.
## Coordinate di ogni striscia: x da 0 (lato sinistro) a `w`, z da -depth/2 a depth/2. Si cammina verso x crescenti.
##
## Pezzi (`items`):
##   ["land"]                       tutta la striscia e' terra       ["slab", x0, x1, z0, z1]   solo questo rettangolo
##   ["ink", x0, x1, z0, z1]        inchiostro fresco: si cammina, e piegando si stampa a specchio sull'altra meta'
##   ["wall", x, z0, z1]            muro di carta                    ["gate", id, x, z0, z1]    porta di carta
##   ["lever", id, x, z]            apre la porta `id`               ["foe", tipo, x, z]
##   ["pine"|"house"|"hill"|"flag", x, z, grandezza]                 sagome che si alzano come in un libro pop-up
##   ["page", "in"|"out", x, z]     il foglio da cui si entra e si esce
## `halves`: disegni a meta' sui bordi di due strisce: quando combaciano diventano veri (aprono `opens` o fanno comparire `chest`).
## `torn`: strappo troppo grande, non si piega. `hero`: dove si arriva.

const GREEN := Color(0.52, 0.72, 0.36)
const SAND := Color(0.93, 0.72, 0.4)
const BLUE := Color(0.4, 0.66, 0.78)
const ROSE := Color(0.88, 0.5, 0.42)
const PALE := Color(0.86, 0.84, 0.76)

const SHEETS := [
	{
		"id": "fold1", "name": "Il Foglio Strappato", "needs": "", "door": Vector3(-4.3, 0.0, 6.9), "depth": 9.0, "hero": [3.4, 1.0],
		"strips": [
			{"w": 7.0, "tint": GREEN, "items": [["land"], ["page", "in", 1.3, -2.6], ["pine", 1.0, 3.2, 1.1], ["pine", 2.6, -3.7, 0.9], ["house", 4.9, -3.2, 1.0], ["flag", 6.2, 3.6, 1.0]]},
			{"w": 6.0, "tint": PALE, "items": []},
			{"w": 7.0, "tint": SAND, "items": [["land"], ["hill", 2.0, -3.3, 1.2], ["pine", 5.6, 3.4, 1.2], ["pine", 4.5, 3.8, 0.8], ["house", 5.2, -3.4, 0.9]]},
			{"w": 8.0, "tint": PALE, "items": []},
			{"w": 7.0, "tint": BLUE, "items": [["land"], ["page", "out", 5.2, 0.0], ["hill", 2.2, -3.3, 1.4], ["pine", 1.8, 3.5, 1.0], ["pine", 5.8, -3.5, 1.2]]},
		],
		"halves": [], "arrive": "f1_in", "leave": "f1_out",
	},
	{
		"id": "fold2", "name": "Le Due Metà", "needs": "fold1", "door": Vector3(1.4, 0.0, -23.6), "depth": 10.0, "hero": [3.0, 1.6],
		"strips": [
			{"w": 6.5, "tint": SAND, "items": [["land"], ["page", "in", 1.2, -2.6], ["pine", 1.0, 3.8, 1.0], ["house", 3.6, -3.9, 1.0]]},
			{"w": 5.0, "tint": ROSE, "items": [["land"], ["wall", 1.3, -5.0, 5.0], ["hill", 3.4, 2.6, 1.3], ["pine", 3.0, 0.2, 1.1], ["pine", 4.0, -0.9, 0.8]]},
			{"w": 6.5, "tint": GREEN, "items": [["land"], ["wall", 6.1, -5.0, -1.1], ["wall", 6.1, 1.1, 5.0], ["gate", "ring", 6.1, -1.1, 1.1], ["house", 3.0, -3.8, 1.1], ["pine", 4.4, 3.9, 1.1]]},
			{"w": 6.0, "tint": BLUE, "items": [["land"], ["wall", 4.4, -5.0, 5.0], ["pine", 2.6, 3.6, 1.2], ["hill", 2.8, -0.9, 0.9]]},
			{"w": 6.5, "tint": SAND, "items": [["land"], ["page", "out", 4.8, 0.0], ["pine", 2.0, -3.8, 1.0], ["flag", 2.2, 3.8, 1.0]]},
		],
		"halves": [
			{"a": 0, "b": 2, "z": 2.4, "r": 1.5, "kind": "ring", "opens": "ring", "text": "Le due metà combaciano: il cerchio è intero, e la porta gli crede."},
			{"a": 1, "b": 3, "z": -3.1, "r": 1.25, "kind": "star", "chest": [0, 4.6, 3.2], "text": "Una stella che nessuno aveva mai visto intera. Dietro di te, qualcosa si è disegnato."},
		],
		"arrive": "f2_in", "leave": "f2_out",
	},
	{
		"id": "fold3", "name": "Inchiostro Fresco", "needs": "fold2", "door": Vector3(-16.6, 0.0, 5.0), "depth": 11.0, "hero": [3.0, 1.0],
		"strips": [
			{"w": 6.5, "tint": BLUE, "items": [["land"], ["page", "in", 1.2, 2.8], ["pine", 1.4, -4.2, 1.1], ["pine", 3.0, 4.4, 0.9], ["house", 4.2, 3.6, 1.0]]},
			{"w": 9.0, "tint": PALE, "items": [["ink", 0.0, 4.5, -3.3, -1.7], ["slab", 6.6, 8.2, -5.5, -3.3], ["lever", "tide", 7.4, -4.6]]},
			{"w": 6.5, "tint": SAND, "items": [["land"], ["wall", 0.35, -5.5, -3.5], ["wall", 0.35, -1.5, 5.5], ["gate", "tide", 0.35, -3.5, -1.5], ["hill", 3.6, 4.1, 1.2], ["pine", 4.6, -4.4, 1.0]]},
			{"w": 7.0, "tint": ROSE, "items": [["land"], ["foe", "guardian", 3.6, -2.4], ["foe", "guardian", 4.4, 1.8], ["foe", "skitter", 5.4, 0.0], ["pine", 1.4, 4.6, 1.0], ["hill", 5.6, -4.4, 1.1]]},
			{"w": 6.5, "tint": GREEN, "items": [["land"], ["page", "out", 4.8, 0.0], ["house", 2.0, -4.2, 1.1], ["pine", 2.4, 4.3, 1.1]]},
		],
		"halves": [], "arrive": "f3_in", "leave": "f3_out",
	},
	{
		"id": "fold4", "name": "Le Forbici", "needs": "fold3", "door": Vector3(-6.6, 0.0, 42.6), "depth": 11.0, "hero": [2.6, 0.6], "boss": 5,
		"strips": [
			{"w": 5.5, "tint": GREEN, "items": [["land"], ["page", "in", 1.0, -3.4], ["pine", 1.2, 4.4, 1.0]]},
			{"w": 5.0, "tint": SAND, "items": [["land"]]},
			{"w": 5.0, "tint": BLUE, "items": [["land"]]},
			{"w": 5.0, "tint": ROSE, "items": [["land"]]},
			{"w": 5.0, "tint": GREEN, "items": [["land"]]},
			{"w": 5.0, "tint": SAND, "items": [["land"]]},
			{"w": 5.5, "tint": BLUE, "items": [["land"], ["pine", 4.4, -4.4, 1.0], ["pine", 4.2, 4.5, 1.1]]},
			{"w": 9.0, "tint": PALE, "torn": true, "items": []},
			{"w": 7.0, "tint": GREEN, "items": [["land"], ["page", "out", 5.2, 0.0], ["house", 2.2, -4.0, 1.2], ["pine", 2.0, 4.0, 1.2], ["hill", 4.6, 4.2, 1.0]]},
		],
		"halves": [], "arrive": "f4_in", "leave": "f4_out",
	},
]

## Le parole di Grinza, la gru di carta. Ogni aiuto le apre una piega, e le pieghe sono i suoi ricordi.
const TALK := {
	"f1_in": ["Oh. Una persona intera! Io sono Grinza. Ero l'angolo di una mappa, poi qualcuno mi ha piegata.",
		"Il foglio è strappato, lo vedo anch'io. Ma un foglio strappato si può ancora piegare.",
		"Guardalo dall'alto, come una mappa. Scegli la striscia di troppo e chiudila: i due lati si toccheranno."],
	"f1_out": ["Hai le mani di chi l'ha già fatto. Le conosco, quelle mani.",
		"Funziona anche fuori di qui: quando riposi a un santuario, apri la mappa e fai toccare due luoghi lontani.",
		"Ahi. Niente, una piega della coda si è aperta. Succede quando aiuto qualcuno."],
	"f2_in": ["Mi hai ritrovata! Credo. Le tue mani, almeno, me le ricordo.",
		"Qui i disegni sono rimasti a metà. Chi li faceva si alzava sempre prima di finire.",
		"Un disegno intero, sui fogli, è una cosa vera. Uno a metà è solo una macchia triste."],
	"f2_out": ["Mi si è aperta un'ala. Non fa male, è solo che... dove ci siamo conosciuti?",
		"Le pieghe sono i miei ricordi, sai. Quando si aprono, scivolano fuori.",
		"Non fare quella faccia. Una mappa che non si apre mai non serve a nessuno."],
	"f3_in": ["Guarda dove metti i piedi: qui l'inchiostro è ancora fresco. Macchia tutto quello che tocca.",
		"Tutto. Anche l'altra metà del foglio."],
	"f3_out": ["C'è scritto qualcosa, dentro di me. L'ho visto adesso, alla rovescia, dove si è aperta la piega.",
		"Non leggerlo. Non ancora. Prima portami dove finiscono i fogli.",
		"Ci sono le Forbici, laggiù. Hanno il compito di tagliare via le parti venute male. Io sono una parte venuta male."],
	"f4_in": ["Eccole. Tagliano solo quando stanno ferme sopra una striscia, e quando tagliano non guardano altro.",
		"Tu sai cosa fare con una striscia di troppo."],
	"f4_open": ["Lo strappo è troppo largo. Questo non si piega: ci vuole un foglio che ci passi sopra.",
		"Ne ho ancora una, di piega. È quella con dentro il tuo nome.",
		"Mi sono divertita. Credo. Cammina piano, che sono sottile."],
	"f4_out": ["Sul foglio, nella tua calligrafia: «Se stai leggendo questo, hai camminato più lontano di me.»",
		"«L'ho piegata perché avessi compagnia. Se si è aperta, vuol dire che ti ha voluto bene.»",
		"I segni delle pieghe sono ancora lì. Le tue mani sanno in che ordine vanno."],
	"back": ["Buongiorno! Ci conosciamo? Io sono... aspetta. Ce l'avevo sulla punta del becco.",
		"Che belle mani che hai. Sembrano mani che piegano bene.",
		"Mi sono rimasti addosso quattro colori. L'ultima piega che si apre è la prima da rifare: chi me l'ha insegnato?",
		"Resto qui, se non ti dispiace. Mi sembra un posto in cui ho già aspettato qualcuno."],
	"name": ["Aspetta. Questa la conosco. Il corpo, un'ala, l'altra ala, la coda...",
		"Il foglio strappato. L'inchiostro sotto i piedi. Le tue mani. Sei tu!",
		"Ho dimenticato tutto quattro volte, e quattro volte mi hai ripiegata. Stavolta me lo scrivo dentro.",
		"Il Primo faceva mappe perché nessuno si perdesse. Tu piegavi me perché nessuno restasse solo. Delle due, preferisco la tua."],
	"friend": ["Eccoti! Hai la sciarpa storta. Ce l'hai sempre storta.",
		"Quando finisci di salvare il mondo, torna a raccontarmelo. Stavolta me lo ricordo."],
}


static func by_id(id: String) -> Dictionary:
	for s: Dictionary in SHEETS:
		if s["id"] == id:
			return s
	return {}
