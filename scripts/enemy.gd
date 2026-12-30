extends CharacterBody3D
## Nemici. Quattro tipi, stessa macchina a stati:
##  - guardian: piccolo automa. Ti nota, ti insegue, carica il colpo (telegrafato) e scatta.
##  - brute:    grosso e lento. Carica a lungo, colpisce forte e in ampio raggio; difficile da stordire.
##  - sentinel: torretta immobile. Ti mira (linea di tiro), poi spara un proiettile che si schiva.
##  - warden:   il Custode (boss). Scatto pesante telegrafato; a meta' vita si infuria: e' piu' veloce e ogni
##              secondo attacco e' una "nova", un anello di proiettili da schivare (rotolo o spazio tra l'uno e l'altro).

signal defeated

enum State { IDLE, CHASE, WINDUP, ATTACK, RECOVER, STAGGER, DEAD }

const ProjectileScript := preload("res://scripts/projectile.gd")
const ShockwaveScript := preload("res://scripts/shockwave.gd")
const BombScript := preload("res://scripts/bomb.gd")
const SpikeScript := preload("res://scripts/spike.gd")
const Settings := preload("res://scripts/settings.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")

## Parametri per tipo. Il guardiano ha esattamente i valori originali.
const CULL_DIST := 20.0   # distanza dal giocatore oltre la quale il modello non si disegna (l'angolo piu' lontano dell'inquadratura sta a ~19 m)
const VIS_RANGE := 30.0   # distanza dalla camera (il terreno visibile arriva a ~26 m)
const KINDS := {
	"guardian": {
		"hp": 3, "aggro": 7.0, "deaggro": 11.0, "speed": 3.0, "trigger": 2.6, "windup": 0.65,
		"lunge_speed": 11.0, "lunge_time": 0.22, "recover": 0.9, "stagger": 0.35, "knockback": 6.0,
		"hit_range": 1.5, "damage": 1, "scale": 1.0, "color": Color(0.32, 0.3, 0.36), "pitch": 1.0,
	},
	"brute": {
		"hp": 6, "aggro": 8.0, "deaggro": 12.0, "speed": 2.1, "trigger": 3.3, "windup": 1.0,
		"lunge_speed": 8.0, "lunge_time": 0.3, "recover": 1.4, "stagger": 0.18, "knockback": 3.0,
		"hit_range": 2.4, "damage": 2, "scale": 1.55, "color": Color(0.38, 0.16, 0.16), "pitch": 0.65, "armor": true,
	},
	"skitter": {
		# Piccolo e veloce: poca vita, telegrafo brevissimo ma lo scatto e' corto e il recupero lungo. Si schiva col
		# rotolo giusto, o si colpisce per primo quando arriva.
		"hp": 2, "aggro": 8.0, "deaggro": 12.0, "speed": 4.6, "trigger": 2.1, "windup": 0.38,
		"lunge_speed": 10.5, "lunge_time": 0.2, "recover": 0.95, "stagger": 0.4, "knockback": 7.0,
		"hit_range": 1.3, "damage": 1, "scale": 0.7, "color": Color(0.2, 0.36, 0.3), "pitch": 1.7,
	},
	"sentinel": {
		"hp": 2, "aggro": 12.0, "deaggro": 14.0, "speed": 0.0, "trigger": 0.0, "windup": 0.85,
		"lunge_speed": 0.0, "lunge_time": 0.0, "recover": 1.7, "stagger": 0.3, "knockback": 1.5,
		"hit_range": 0.0, "damage": 1, "scale": 1.0, "color": Color(0.25, 0.3, 0.4), "pitch": 1.4,
	},
	"warden": {
		"hp": 15, "aggro": 9.0, "deaggro": 18.0, "speed": 2.8, "trigger": 3.2, "windup": 0.92,
		"lunge_speed": 12.0, "lunge_time": 0.28, "recover": 1.18, "stagger": 0.1, "knockback": 1.0,
		"hit_range": 2.3, "damage": 2, "scale": 1.9, "color": Color(0.16, 0.3, 0.36), "pitch": 0.5, "armor": true,
	},
	"shield": {
		# Scudiero: davanti e' chiuso. Si aggira, si para, si colpisce mentre recupera, o si sfonda col colpo caricato.
		"hp": 4, "aggro": 8.0, "deaggro": 12.0, "speed": 2.3, "trigger": 2.4, "windup": 0.75,
		"lunge_speed": 9.5, "lunge_time": 0.22, "recover": 1.25, "stagger": 0.35, "knockback": 3.0,
		"hit_range": 1.6, "damage": 1, "scale": 1.1, "color": Color(0.42, 0.4, 0.3), "pitch": 0.85, "guard": true,
	},
	"bomber": {
		# Fuochista: tiene le distanze e lancia bombe dove sta il robot. Da vicino non sa che fare.
		"hp": 3, "aggro": 11.0, "deaggro": 14.0, "speed": 2.7, "trigger": 8.0, "windup": 0.8,
		"lunge_speed": 0.0, "lunge_time": 0.0, "recover": 2.0, "stagger": 0.4, "knockback": 6.0,
		"hit_range": 1.0, "damage": 1, "scale": 0.95, "color": Color(0.5, 0.3, 0.18), "pitch": 1.1,
	},
	"mender": {
		# Rammendatore: non attacca, ripara gli altri e scappa. Va preso per primo (o tirato col rampino).
		"hp": 2, "aggro": 10.0, "deaggro": 15.0, "speed": 2.8, "trigger": 0.0, "windup": 1.0,
		"lunge_speed": 0.0, "lunge_time": 0.0, "recover": 0.5, "stagger": 0.6, "knockback": 7.0,
		"hit_range": 1.0, "damage": 0, "scale": 0.85, "color": Color(0.3, 0.5, 0.44), "pitch": 1.6,
	},
	"blot": {
		# Macchia d'inchiostro: striscia sotto il foglio (intoccabile) e ne esce solo per colpire.
		"hp": 2, "aggro": 9.0, "deaggro": 14.0, "speed": 4.2, "trigger": 1.9, "windup": 0.6,
		"lunge_speed": 7.5, "lunge_time": 0.22, "recover": 1.3, "stagger": 0.5, "knockback": 4.0,
		"hit_range": 1.4, "damage": 1, "scale": 0.95, "color": Color(0.16, 0.15, 0.24), "pitch": 1.2,
	},
	"eraser": {
		# La Gomma: si libra sul foglio e cancella il pavimento a lastre. Dopo aver cancellato riprende fiato.
		"hp": 20, "aggro": 11.0, "deaggro": 26.0, "speed": 3.0, "trigger": 3.0, "windup": 0.85,
		"lunge_speed": 12.0, "lunge_time": 0.28, "recover": 1.18, "stagger": 0.15, "knockback": 0.6,
		"hit_range": 2.1, "damage": 1, "scale": 1.6, "color": Color(0.95, 0.86, 0.84), "pitch": 0.55, "armor": true,
	},
	"dam": {
		# La Diga: lentissima, onde d'urto e una carrozza di ferro. Si attraversano le onde rotolando.
		"hp": 19, "aggro": 9.0, "deaggro": 20.0, "speed": 2.0, "trigger": 3.2, "windup": 0.95,
		"lunge_speed": 10.0, "lunge_time": 0.3, "recover": 1.4, "stagger": 0.12, "knockback": 0.8,
		"hit_range": 2.3, "damage": 2, "scale": 1.7, "color": Color(0.22, 0.42, 0.52), "pitch": 0.5, "armor": true,
	},
	"beacon": {
		# Il Faro: immobile, ventagli e spirali di luce. I proiettili si possono rimandare indietro.
		"hp": 11, "aggro": 10.0, "deaggro": 16.0, "speed": 0.0, "trigger": 0.0, "windup": 0.8,
		"lunge_speed": 0.0, "lunge_time": 0.0, "recover": 1.1, "stagger": 0.15, "knockback": 0.0,
		"hit_range": 1.6, "damage": 1, "scale": 1.5, "color": Color(0.55, 0.42, 0.22), "pitch": 1.3, "armor": true,
	},
	"ringer": {
		# Il Campanaro: ogni rintocco e' un'onda; tre rintocchi, tre onde.
		"hp": 18, "aggro": 9.0, "deaggro": 18.0, "speed": 3.0, "trigger": 2.9, "windup": 0.8,
		"lunge_speed": 11.0, "lunge_time": 0.25, "recover": 1.2, "stagger": 0.15, "knockback": 1.5,
		"hit_range": 2.0, "damage": 1, "scale": 1.45, "color": Color(0.5, 0.38, 0.62), "pitch": 0.75, "armor": true,
	},
	"zero": {
		# Calco Zero: scudo di gesso davanti e bombe da lontano. Tutto cio' che si e' imparato, insieme.
		"hp": 10, "aggro": 9.0, "deaggro": 18.0, "speed": 2.6, "trigger": 2.8, "windup": 0.85,
		"lunge_speed": 11.0, "lunge_time": 0.25, "recover": 1.5, "stagger": 0.2, "knockback": 1.5,
		"hit_range": 2.0, "damage": 1, "scale": 1.4, "color": Color(0.74, 0.7, 0.64), "pitch": 0.6, "guard": true,
	},
	"double": {
		# L'altro Cartografo: combatte come il robot. Due fendenti rapidi, poi uno caricato (corazza e 2 cuori); schiva di
		# lato i colpi semplici ma non quello caricato. Infuriato aggiunge l'anello di proiettili (che si possono parare).
		"hp": 19, "aggro": 9.0, "deaggro": 30.0, "speed": 3.9, "trigger": 2.8, "windup": 0.5,
		"lunge_speed": 12.0, "lunge_time": 0.2, "recover": 0.8, "stagger": 0.22, "knockback": 4.0,
		"hit_range": 1.7, "damage": 1, "scale": 1.15, "color": Color(0.34, 0.3, 0.46), "pitch": 1.25,
	},
	# --- Arcipelago ---
	"thorn": {
		# Rovo: abbassa la testa e carica dritto. Se finisce contro qualcosa si stordisce da solo; se finisce nel mare, peggio per lui.
		"hp": 3, "aggro": 9.0, "deaggro": 13.0, "speed": 2.6, "trigger": 5.5, "windup": 0.85,
		"lunge_speed": 12.0, "lunge_time": 0.62, "recover": 1.35, "stagger": 0.35, "knockback": 5.0,
		"hit_range": 1.35, "damage": 1, "scale": 1.0, "color": Color(0.3, 0.42, 0.22), "pitch": 0.9,
	},
	"gull": {
		# Gabbiano di lamiera: gira attorno in quota e si butta. Si colpisce quando scende, o quando riprende fiato.
		"hp": 2, "aggro": 10.0, "deaggro": 15.0, "speed": 4.4, "trigger": 4.2, "windup": 0.6,
		"lunge_speed": 13.0, "lunge_time": 0.42, "recover": 1.25, "stagger": 0.45, "knockback": 7.0,
		"hit_range": 1.25, "damage": 1, "scale": 0.85, "color": Color(0.8, 0.84, 0.9), "pitch": 1.8,
	},
	"crab": {
		# Granchio di sale: si muove di lato e davanti e' tutto corazza. Va girato, parato o sfondato.
		"hp": 3, "aggro": 8.0, "deaggro": 12.0, "speed": 3.2, "trigger": 2.3, "windup": 0.6,
		"lunge_speed": 9.0, "lunge_time": 0.24, "recover": 1.2, "stagger": 0.4, "knockback": 4.0,
		"hit_range": 1.55, "damage": 1, "scale": 0.95, "color": Color(0.85, 0.6, 0.58), "pitch": 1.3, "guard": true,
	},
	"drowned": {
		# Annegato: la prima volta che cade si rialza. Un colpo caricato (o una bomba) lo convince subito.
		"hp": 3, "aggro": 8.0, "deaggro": 12.0, "speed": 2.4, "trigger": 2.5, "windup": 0.7,
		"lunge_speed": 9.5, "lunge_time": 0.24, "recover": 1.05, "stagger": 0.35, "knockback": 4.5,
		"hit_range": 1.55, "damage": 1, "scale": 1.05, "color": Color(0.22, 0.42, 0.44), "pitch": 0.6,
	},
	"stag": {
		# Il Cervo di Rovi: cariche lunghissime e spuntoni che inseguono. Contro un tronco si stordisce.
		"hp": 21, "aggro": 10.0, "deaggro": 22.0, "speed": 3.0, "trigger": 3.0, "windup": 0.85,
		"lunge_speed": 12.0, "lunge_time": 0.26, "recover": 1.2, "stagger": 0.14, "knockback": 0.8,
		"hit_range": 2.1, "damage": 1, "scale": 1.6, "color": Color(0.32, 0.4, 0.24), "pitch": 0.6, "armor": true,
	},
	"vane": {
		# La Banderuola: raffiche che spingono verso il bordo, poi ventagli e spirali.
		"hp": 18, "aggro": 10.0, "deaggro": 22.0, "speed": 3.2, "trigger": 2.9, "windup": 0.8,
		"lunge_speed": 12.5, "lunge_time": 0.26, "recover": 1.2, "stagger": 0.15, "knockback": 1.0,
		"hit_range": 2.0, "damage": 1, "scale": 1.45, "color": Color(0.62, 0.68, 0.78), "pitch": 1.1, "armor": true,
	},
	"queen": {
		# La Regina del Sale: davanti e' chiusa, e fa crescere corone di sale attorno al robot.
		"hp": 17, "aggro": 10.0, "deaggro": 22.0, "speed": 2.6, "trigger": 3.0, "windup": 0.85,
		"lunge_speed": 11.0, "lunge_time": 0.27, "recover": 1.4, "stagger": 0.18, "knockback": 0.8,
		"hit_range": 2.2, "damage": 1, "scale": 1.6, "color": Color(0.92, 0.7, 0.72), "pitch": 0.7, "guard": true,
	},
	"captain": {
		# Il Capitano: carica, cannonate, e la marea che si alza a ondate.
		"hp": 22, "aggro": 10.0, "deaggro": 22.0, "speed": 3.0, "trigger": 3.0, "windup": 0.8,
		"lunge_speed": 12.0, "lunge_time": 0.26, "recover": 1.15, "stagger": 0.15, "knockback": 1.0,
		"hit_range": 2.1, "damage": 1, "scale": 1.5, "color": Color(0.34, 0.5, 0.58), "pitch": 0.5, "armor": true,
	},
	"scribe": {
		# Scriba: scrive una riga di punte che corre verso il robot. Se gli si arriva addosso si cancella e si riscrive piu' in la'.
		"hp": 3, "aggro": 10.0, "deaggro": 14.0, "speed": 2.2, "trigger": 7.5, "windup": 0.9,
		"lunge_speed": 0.0, "lunge_time": 0.0, "recover": 1.9, "stagger": 0.45, "knockback": 5.0,
		"hit_range": 1.0, "damage": 1, "scale": 1.0, "color": Color(0.34, 0.27, 0.42), "pitch": 1.25,
	},
	"jelly": {
		# Medusa: va alla deriva, poi si accende. Da accesa non si tocca (scotta chi la colpisce); da spenta e' indifesa.
		"hp": 3, "aggro": 8.5, "deaggro": 13.0, "speed": 1.8, "trigger": 2.9, "windup": 0.8,
		"lunge_speed": 2.3, "lunge_time": 1.25, "recover": 1.7, "stagger": 0.4, "knockback": 5.0,
		"hit_range": 1.55, "damage": 1, "scale": 1.05, "color": Color(0.5, 0.46, 0.72), "pitch": 1.8,
	},
	"mimic": {
		# Forziere falso: sta fermo finche' non lo si sfiora. Indizi: non fa luce intorno, e il coperchio ogni tanto respira.
		"hp": 5, "aggro": 1.9, "deaggro": 12.0, "speed": 3.5, "trigger": 2.5, "windup": 0.6,
		"lunge_speed": 10.0, "lunge_time": 0.24, "recover": 1.15, "stagger": 0.3, "knockback": 4.0,
		"hit_range": 1.5, "damage": 1, "scale": 1.0, "color": Color(0.17, 0.21, 0.28), "pitch": 0.75,
	},
	"blank": {
		# Il Bianco: cancella, chiude in un cerchio, soffia via. Quando gli resta poco non prende piu' fiato tra una mossa e l'altra.
		"hp": 30, "aggro": 12.0, "deaggro": 30.0, "speed": 3.2, "trigger": 3.0, "windup": 0.85,
		"lunge_speed": 12.5, "lunge_time": 0.28, "recover": 1.25, "stagger": 0.14, "knockback": 0.5,
		"hit_range": 2.1, "damage": 1, "scale": 1.7, "color": Color(0.96, 0.96, 0.98), "pitch": 0.4, "armor": true,
	},
}
## Nemici con piu' mosse: le alternano in quest'ordine. `lunge` e' lo scatto normale.
const PLANS := {
	"eraser": ["lunge", "erase", "lunge", "erase", "rings"],
	"dam": ["lunge", "ring", "lunge", "rings"],
	"beacon": ["volley", "spiral"],
	"ringer": ["ring", "lunge", "rings"],
	"zero": ["lunge", "bombs", "lunge", "ring"],
	"bomber": ["bomb"],
	"scribe": ["line", "line", "chase"],
	"stag": ["charge", "roots", "lunge", "charge"],
	"vane": ["lunge", "gust", "volley", "lunge", "spiral"],
	"queen": ["lunge", "crown", "lunge", "ring", "crown"],
	"captain": ["lunge", "bombs", "charge", "rings"],
	"blank": ["lunge", "erase", "crown", "spiral", "charge", "erase", "gust", "rings"],
}
const PATTERN_CFG := {
	"erase": {"windup": 1.25, "recover": 1.2},
	"ring": {"windup": 0.95, "recover": 1.3},
	"rings": {"windup": 1.15, "recover": 1.9},
	"volley": {"windup": 0.75, "recover": 1.1},
	"spiral": {"windup": 1.0, "recover": 2.6},
	"bombs": {"windup": 0.9, "recover": 1.7},
	"bomb": {"windup": 0.8, "recover": 2.0},
	"line": {"windup": 0.9, "recover": 1.9},
	"chase": {"windup": 0.9, "recover": 2.6},
	"charge": {"windup": 1.0, "recover": 1.5, "lunge_speed": 14.0, "lunge_time": 0.6},
	"roots": {"windup": 0.8, "recover": 2.3},
	"crown": {"windup": 0.9, "recover": 2.0},
	"gust": {"windup": 1.0, "recover": 1.9},
}
const RANGED_TRIGGER := 6.5
const BOSSES := ["warden", "double", "dam", "beacon", "ringer", "zero", "eraser", "stag", "vane", "queen", "captain", "blank"]
const FLYERS := ["eraser", "gull", "blank", "jelly"]   ## si librano: il vuoto non li riguarda
const HEAVY_KINDS := ["brute", "sentinel", "warden", "double", "dam", "beacon", "ringer", "zero", "eraser", "blot", "stag", "vane", "queen", "captain", "blank"]   # il rampino non li smuove
const BLINK_DIST := 2.7       ## lo Scriba si riscrive altrove se il robot gli arriva cosi' vicino
const BLINK_COOLDOWN := 4.5
const DODGE_TIME := 0.26
const DODGE_COOLDOWN := 3.4
const LOOK_EVERY := 0.15    ## ogni quanto controlla se vede il robot
const FORGET_AFTER := 4.0   ## secondi senza vederlo dopo i quali lascia perdere
const ISLES_Z := 135.0     ## da qui in poi c'e' il mare: chi insegue costeggia i bordi
const SLEEP_DIST := 34.0   ## a riposo e cosi' lontano dal robot un nemico non calcola nulla
const NOVA_SHOTS := 10
const NOVA_SPEED := 6.0
const NOVA_TRIGGER := 7.0
const GRAVITY := 25.0
## Dislivello massimo per considerare il giocatore "sullo stesso livello". Deve stare ben sotto i 2 m
## dei gradini del livello (altopiano e terrazza): chi sta sotto non va ingaggiato, ma sulla meta' alta
## di una rampa si'.
const LEVEL_DY := 1.2
## Sotto questa quota un nemico e' caduto nel vuoto.
const FALL_Y := -2.5
const SENTINEL_RANGE := 11.0
const PROJECTILE_SPEED := 8.5

## Va impostato PRIMA di aggiungere il nodo alla scena.
var kind := "guardian"
## Chiave che si ottiene sconfiggendolo (dai dati del livello). Va impostato prima di aggiungere il nodo.
var grants := ""
## Gruppo (arena): sconfitti tutti i suoi nemici si ottiene la chiave con questo nome.
var group := ""
var target: Node3D
var hp := 3
var max_hp := 3
var alive := true
var state: State = State.IDLE
var spawn_position := Vector3.ZERO
var arena := Rect2()           ## chi vola e cancella il pavimento non esce da qui: fuori sarebbe irraggiungibile

var enraged := false   ## solo il Custode: seconda fase (a meta' vita)
var _attacks := 0
var _pattern := "lunge"
var _cfg: Dictionary
var _t := 0.0
var _lock_dir := Vector3.FORWARD
var _lock_aim := Vector3.FORWARD   ## direzione di tiro in 3D (verso il petto del bersaglio)
var _hit_done := false
var _stun := 0.0          ## > 0: stordito piu' a lungo del solito (parata, colpo caricato, bomba, rampino)
var _exposed := false     ## dopo una parata: il prossimo colpo fa 1 danno in piu'
var _visual: Node3D
var _cull_t := 0.0
var _wheels: MeshInstance3D            ## ruote (guardiano, bruto, Custode)
var _legs: Array[MeshInstance3D] = []  ## coppie di zampe diagonali (scattante)
var _core: MeshInstance3D              ## nucleo del Custode
var _anim_t := 0.0
var _seen := false        ## vede il robot? (aggiornato ogni LOOK_EVERY)
var _unseen := 0.0
var _look_t := 0.0
var _queue: Array = []    ## mosse in piu' tempi: [{t: secondi che mancano, do: Callable}]
var _spin := 0.0          ## angolo della spirale del Faro
var _ally: Node3D         ## chi sta riparando il Rammendatore
var _heal_t := 0.0
var _dodge_t := 0.0       ## > 0: sta schivando (invulnerabile)
var _dodge_cd := 0.0
var _dodge_dir := Vector3.ZERO
var _rose := false        ## l'Annegato si e' gia' rialzato
var _side := 1.0          ## verso in cui gira il gabbiano o si sposta il granchio
var spawn_yaw := 0.0      ## il forziere falso guarda dalla parte giusta
var _robot: Node3D        ## il bersaglio vero, mentre insegue una Sagoma
var _lid: Node3D          ## coperchio del forziere falso
var _blink_cd := 0.0
var _spinner: Node3D      ## la freccia della Banderuola
var _model: Node3D
var _col: CollisionShape3D
var _body_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _warn: MeshInstance3D
var _flash_tween: Tween
var _body_color := Color(0.32, 0.3, 0.36)


var ambush := ""        ## gruppo d'agguato ("" = nessuno)
var folded := false
var _ran_over: Array[Node] = []
const UNFOLD_DIST := 3.4


func _ready() -> void:
	_cfg = KINDS.get(kind, KINDS["guardian"])
	max_hp = Settings.enemy_hp(int(_cfg["hp"]))
	hp = max_hp
	_body_color = _cfg["color"]
	add_to_group("enemies")
	spawn_position = global_position
	floor_snap_length = 0.4
	var sc: float = _cfg["scale"]

	_col = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45 * sc
	shape.height = 1.0 * sc if kind != "sentinel" else 1.2
	_col.shape = shape
	_col.position.y = shape.height * 0.5
	add_child(_col)

	_visual = Node3D.new()
	_visual.rotation_degrees.y = spawn_yaw
	add_child(_visual)
	_model = Node3D.new()
	_model.scale = Vector3.ONE * sc
	_visual.add_child(_model)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _body_color   # gia' schiarito in _ready
	_body_mat.roughness = 0.6
	_body_mat.vertex_color_use_as_albedo = true   # sfumature dei pezzi nei vertici, tinta del tipo nel materiale
	_body_mat.rim_enabled = true   # bordo di luce dello stesso colore del corpo, piu' chiaro: i nemici si leggono nel buio
	_body_mat.rim = 0.5
	_body_mat.rim_tint = 0.4
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(1.0, 0.25, 0.2)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.25, 0.2)
	_eye_mat.emission_energy_multiplier = 2.0

	if kind == "sentinel":
		_build_sentinel_model()
	else:
		_build_walker_model()
	if kind == "warden":
		_eye_mat.albedo_color = Color(1.0, 0.65, 0.15)
		_eye_mat.emission = Color(1.0, 0.65, 0.15)

	# Segnale a terra durante la carica: un anello (guardiano, bruto) o una linea di tiro (sentinella).
	_warn = MeshInstance3D.new()
	if kind == "sentinel":
		var line := BoxMesh.new()
		line.size = Vector3(0.14, 0.02, SENTINEL_RANGE)
		_warn.mesh = line
	else:
		var disc := CylinderMesh.new()
		var r: float = float(_cfg["hit_range"]) + 0.0
		disc.top_radius = maxf(1.5, r)
		disc.bottom_radius = disc.top_radius
		disc.height = 0.02
		_warn.mesh = disc
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(1.0, 0.2, 0.15, 0.35)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn.material_override = wm
	_warn.position.y = 0.04
	_warn.visible = false
	add_child(_warn)


func _build_walker_model() -> void:
	_add_mesh(Fx.cached_mesh("enemy_" + kind, _walker_body.bind(kind)), _body_mat, Vector3.ZERO)
	_add_mesh(Fx.cached_mesh("enemy_eye_" + kind, _walker_eye.bind(kind)), _eye_mat, Vector3.ZERO)
	if kind == "skitter":
		for i in range(2):
			_legs.append(_add_mesh(Fx.cached_mesh("enemy_legs_%d" % i, _leg_pair.bind(i)), _body_mat, Vector3(0, 0.42, 0)))
	elif kind == "crab" or kind == "queen":
		for i in range(2):
			_legs.append(_add_mesh(Fx.cached_mesh("enemy_legs_%d" % i, _leg_pair.bind(i)), _body_mat, Vector3(0, 0.42, 0)))
	elif kind in ["guardian", "brute", "warden", "shield", "bomber", "dam", "zero"]:
		_wheels = _add_mesh(Fx.cached_mesh("enemy_wheels", _wheel_pair), _body_mat, Vector3(0, 0.25, 0))
	if kind == "mimic":
		_lid = _add_mesh(Fx.cached_mesh("enemy_mimic_lid", _mimic_lid), _body_mat, Vector3(0, 0.5, 0.3))
		var band := _add_mesh(Fx.cached_mesh("enemy_mimic_band", func() -> Mesh:
			var k := MeshKit.new(true)
			k.box(Vector3(0.12, 0.29, 0.68), 0.11, Vector3(0, 0.1, -0.3))
			k.box(Vector3(0.2, 0.2, 0.08), 0.03, Vector3(0, -0.04, -0.63))
			return k.mesh()), _eye_mat, Vector3.ZERO)
		_model.remove_child(band)
		_lid.add_child(band)
	if kind == "vane":
		_spinner = _add_mesh(Fx.cached_mesh("enemy_vane_arrow", func() -> Mesh:
			var k := MeshKit.new(true)
			k.box(Vector3(0.05, 0.05, 1.5), 0.01)
			k.frustum(0.2, 0.0, 0.34, 4, Vector3(0, 0, -0.72), Color(1.8, 1.5, 0.8), Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(1, 1, 0.3)))
			k.box(Vector3(0.03, 0.5, 0.44), 0.01, Vector3(0, 0.08, 0.6), Color(1.8, 1.5, 0.8))
			k.box(Vector3(0.05, 0.34, 0.6), 0.02, Vector3(0, 0.24, 0.0), Color(1.4, 1.4, 1.4))   # la sagoma di un gallo
			k.box(Vector3(0.05, 0.24, 0.2), 0.02, Vector3(0, 0.46, -0.24), Color(1.6, 0.7, 0.6))
			return k.mesh()), _body_mat, Vector3(0, 1.5, 0))
	if kind == "double":   # spada luminosa, come quella del robot ma viola
		var blade_mat := StandardMaterial3D.new()
		blade_mat.albedo_color = Color(0.75, 0.6, 1.0)
		blade_mat.emission_enabled = true
		blade_mat.emission = Color(0.65, 0.45, 1.0)
		blade_mat.emission_energy_multiplier = 1.6
		_core = _add_mesh(Fx.cached_mesh("enemy_blade", func() -> Mesh:
			var k := MeshKit.new(true)
			k.box(Vector3(0.08, 0.08, 0.95), 0.02, Vector3(0, 0, -0.55))
			k.box(Vector3(0.24, 0.08, 0.08), 0.02, Vector3(0, 0, -0.06), Color(0.4, 0.4, 0.4))
			return k.mesh()), blade_mat, Vector3(0.42, 0.5, -0.1))
	if kind == "warden":
		# Il nucleo luminoso sulla schiena: sembra un archivio che cammina.
		var core_mat := StandardMaterial3D.new()
		core_mat.albedo_color = Color(0.4, 1.0, 0.9)
		core_mat.emission_enabled = true
		core_mat.emission = Color(0.4, 1.0, 0.9)
		core_mat.emission_energy_multiplier = 1.8
		_core = _add_mesh(Fx.cached_mesh("enemy_core", func() -> Mesh:
			var k := MeshKit.new(true)
			k.frustum(0.0, 0.17, 0.18, 6)
			k.frustum(0.17, 0.0, 0.18, 6, Vector3(0, 0.18, 0))
			return k.mesh()), core_mat, Vector3(0.0, 1.22, 0.3))


## Il corpo in una mesh sola (davanti = -Z). Ogni tipo ha una sagoma che si riconosce dall'alto.
static func _walker_body(k_kind: String) -> Mesh:
	var k := MeshKit.new(true)
	var dark := Color(0.45, 0.45, 0.5)
	var light := Color(1.45, 1.4, 1.35)
	match k_kind:
		"skitter":   # un insetto: corpo basso e appuntito, coda alzata
			k.box(Vector3(0.66, 0.34, 0.8), 0.14, Vector3(0, 0.5, 0.05))
			k.frustum(0.24, 0.04, 0.5, 5, Vector3(0, 0.52, -0.25), light, Basis(Vector3.RIGHT, -PI * 0.5))
			k.frustum(0.13, 0.02, 0.55, 5, Vector3(0, 0.6, 0.35), dark, Basis(Vector3.RIGHT, 0.6))
			for sx: float in [-0.17, 0.17]:
				k.frustum(0.03, 0.01, 0.4, 4, Vector3(sx, 0.64, -0.2), dark, Basis(Vector3.RIGHT, -0.7) * Basis(Vector3.BACK, -sx * 2.0))
			return k.mesh()
		"double":   # la sagoma del robot, un po' piu' spigolosa: rotolo sulla schiena compreso
			k.lathe(PackedVector2Array([Vector2(0, 0.1), Vector2(0.17, 0.11), Vector2(0.27, 0.19), Vector2(0.31, 0.32), Vector2(0.27, 0.48), Vector2(0.19, 0.6), Vector2(0, 0.64)]), 14)
			k.lathe(PackedVector2Array([Vector2(0, 0.6), Vector2(0.2, 0.615), Vector2(0.31, 0.69), Vector2(0.35, 0.82), Vector2(0.33, 0.96), Vector2(0.24, 1.08), Vector2(0, 1.14)]), 16, Vector3.ZERO, light, light)
			k.box(Vector3(0.46, 0.25, 0.16), 0.11, Vector3(0, 0.84, -0.275), dark)
			k.frustum(0.02, 0.02, 0.22, 4, Vector3(0, 1.1, 0), dark, Basis(Vector3.BACK, 0.5))   # antenna piegata
			k.lathe(PackedVector2Array([Vector2(0.1, 0.54), Vector2(0.25, 0.555), Vector2(0.28, 0.6), Vector2(0.24, 0.65), Vector2(0.1, 0.66)]), 14, Vector3.ZERO, dark, dark)
			k.frustum(0.08, 0.08, 0.52, 6, Vector3(0.2, 0.35, 0.28), Color(2.0, 1.9, 1.3), Basis(Vector3.BACK, 0.9))
			for sx: float in [-1.0, 1.0]:
				k.frustum(0.11, 0.08, 0.14, 6, Vector3(0.34 * sx, 0.56, 0), dark)
				k.box(Vector3(0.2, 0.12, 0.3), 0.05, Vector3(0.15 * sx, 0.06, -0.04), dark)
		"shield":   # guardiano basso dietro una lastra curva
			k.box(Vector3(0.78, 0.5, 0.86), 0.12, Vector3(0, 0.5, 0.12))
			k.box(Vector3(0.5, 0.34, 0.46), 0.1, Vector3(0, 0.88, 0.16), light)
			k.box(Vector3(0.62, 1.05, 0.12), 0.05, Vector3(0, 0.66, -0.62), Color(1.7, 1.6, 1.35))
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.36, 1.0, 0.1), 0.04, Vector3(0.44 * sx, 0.65, -0.52), Color(1.5, 1.4, 1.2), Basis(Vector3.UP, 0.5 * sx))
			k.frustum(0.16, 0.05, 0.16, 6, Vector3(0, 0.72, -0.68), dark, Basis(Vector3.RIGHT, -PI * 0.5))
		"bomber":   # una stufa con un mortaio sulla schiena
			k.frustum(0.36, 0.44, 0.5, 9, Vector3(0, 0.28, 0))
			k.frustum(0.44, 0.24, 0.22, 9, Vector3(0, 0.78, 0), light)
			k.frustum(0.2, 0.26, 0.6, 8, Vector3(0, 0.8, 0.16), dark, Basis(Vector3.RIGHT, -0.45))
			k.frustum(0.27, 0.27, 0.08, 8, Vector3(0, 1.32, -0.09), Color(1.8, 1.4, 0.7), Basis(Vector3.RIGHT, -0.45))
			for sx: float in [-0.34, 0.34]:
				k.frustum(0.12, 0.12, 0.14, 7, Vector3(sx, 0.62, 0.3), dark)
		"mender":   # un ragnetto da cucito: rocchetto, braccia sottili, ago
			k.frustum(0.3, 0.3, 0.08, 9, Vector3(0, 0.42, 0), light)
			k.frustum(0.18, 0.18, 0.34, 9, Vector3(0, 0.5, 0), Color(1.2, 1.6, 1.4))
			k.frustum(0.3, 0.3, 0.08, 9, Vector3(0, 0.84, 0), light)
			k.frustum(0.03, 0.0, 0.7, 5, Vector3(0.1, 0.9, 0), Color(2.2, 2.2, 2.2), Basis(Vector3.BACK, -0.35))
			for i in range(4):
				var b := Basis(Vector3.UP, TAU * (i + 0.5) / 4.0)
				k.frustum(0.035, 0.02, 0.5, 5, b * Vector3(0.24, 0.44, 0), dark, b * Basis(Vector3.BACK, -2.5))
		"blot":   # una goccia densa con creste d'onda
			k.frustum(0.52, 0.46, 0.14, 11, Vector3.ZERO)
			k.frustum(0.46, 0.3, 0.42, 11, Vector3(0, 0.14, 0), light)
			k.frustum(0.3, 0.06, 0.34, 11, Vector3(0, 0.56, 0), light)
			for i in range(5):
				var b := Basis(Vector3.UP, TAU * i / 5.0 + 0.3)
				k.frustum(0.12, 0.0, 0.3, 6, b * Vector3(0.46, 0.04, 0), Color.WHITE, b * Basis(Vector3.BACK, -0.9))
		"eraser":   # una gomma da disegno consumata su un angolo, con la fascia di carta
			k.box(Vector3(1.05, 1.1, 0.62), 0.14, Vector3(0, 0.8, 0))
			k.box(Vector3(1.12, 0.5, 0.7), 0.04, Vector3(0, 0.72, 0), Color(0.42, 0.5, 0.75))
			k.box(Vector3(1.14, 0.06, 0.72), 0.01, Vector3(0, 0.95, 0), Color(0.95, 0.85, 0.5))
			k.box(Vector3(1.14, 0.06, 0.72), 0.01, Vector3(0, 0.49, 0), Color(0.95, 0.85, 0.5))
			k.box(Vector3(0.5, 0.3, 0.56), 0.12, Vector3(0.24, 0.2, 0), Color(0.8, 0.72, 0.72), Basis(Vector3.BACK, 0.4))
			for i in range(6):   # briciole
				k.box(Vector3.ONE * (0.08 + 0.02 * (i % 3)), 0.02, Vector3(sin(i * 1.9) * 0.62, 0.12 + 0.07 * (i % 4), cos(i * 2.3) * 0.5), Color(0.85, 0.75, 0.75))
		"dam":   # una paratoia che cammina, con due ruote da mulino ai fianchi
			k.box(Vector3(1.0, 0.72, 0.9), 0.08, Vector3(0, 0.6, 0.06))
			k.box(Vector3(1.2, 0.95, 0.14), 0.04, Vector3(0, 0.68, -0.5), light)
			for y: float in [0.36, 0.66, 0.96]:
				k.box(Vector3(1.26, 0.08, 0.08), 0.02, Vector3(0, y, -0.58), dark)
			k.box(Vector3(0.5, 0.3, 0.4), 0.08, Vector3(0, 1.12, 0.06), light)
			for sx: float in [-1.0, 1.0]:
				for i in range(8):
					var b := Basis(Vector3.RIGHT, TAU * i / 8.0)
					k.box(Vector3(0.16, 0.12, 0.26), 0.02, Vector3(0.64 * sx, 0.72, 0.16) + b * Vector3(0, 0.36, 0), dark, b)
				k.frustum(0.3, 0.3, 0.08, 10, Vector3(0.6 * sx + 0.04, 0.72, 0.16), light, Basis(Vector3.BACK, PI * 0.5))
		"beacon":   # un faro tozzo
			k.frustum(0.5, 0.44, 0.18, 8, Vector3.ZERO, dark)
			k.frustum(0.38, 0.26, 0.72, 8, Vector3(0, 0.18, 0))
			k.frustum(0.3, 0.3, 0.1, 8, Vector3(0, 0.44, 0), light)
			k.frustum(0.4, 0.4, 0.08, 8, Vector3(0, 0.9, 0), dark)
			for i in range(6):
				var b := Basis(Vector3.UP, TAU * i / 6.0)
				k.box(Vector3(0.05, 0.42, 0.05), 0.01, b * Vector3(0.32, 1.16, 0), dark)
			k.frustum(0.42, 0.0, 0.36, 8, Vector3(0, 1.36, 0), light)
		"ringer":   # una campana che cammina, con due martelli
			k.frustum(0.5, 0.44, 0.14, 12, Vector3(0, 0.22, 0), light)
			k.frustum(0.44, 0.28, 0.6, 12, Vector3(0, 0.36, 0))
			k.frustum(0.28, 0.1, 0.18, 12, Vector3(0, 0.96, 0))
			k.frustum(0.1, 0.1, 0.12, 6, Vector3(0, 1.14, 0), dark)
			k.frustum(0.12, 0.12, 0.22, 8, Vector3.ZERO, dark)
			for sx: float in [-1.0, 1.0]:
				k.frustum(0.05, 0.05, 0.62, 5, Vector3(0.42 * sx, 0.78, -0.05), dark, Basis(Vector3.BACK, -0.9 * sx) * Basis(Vector3.RIGHT, -0.5))
				k.box(Vector3(0.26, 0.26, 0.36), 0.06, Vector3(0.88 * sx, 1.14, -0.3), light)
		"zero":   # un calco enorme e incompleto, con lo scudo fatto di stampo
			k.frustum(0.3, 0.44, 0.3, 9, Vector3(0, 0.2, 0.06))
			k.frustum(0.44, 0.3, 0.42, 9, Vector3(0, 0.5, 0.06))
			k.frustum(0.18, 0.28, 0.14, 9, Vector3(0, 0.92, 0.04), light)
			k.frustum(0.28, 0.2, 0.1, 9, Vector3(0, 1.06, 0.04), light)   # manca la calotta
			k.box(Vector3(0.9, 0.95, 0.14), 0.05, Vector3(-0.1, 0.66, -0.58), Color(0.62, 0.46, 0.34))
			k.box(Vector3(0.98, 0.1, 0.18), 0.03, Vector3(-0.1, 0.9, -0.6), dark)
			k.frustum(0.13, 0.1, 0.5, 7, Vector3(0.46, 0.62, 0), Color.WHITE, Basis(Vector3.RIGHT, -1.1))
		"brute":
			k.box(Vector3(0.96, 0.62, 1.12), 0.14, Vector3(0, 0.54, 0))
			k.box(Vector3(0.74, 0.34, 0.62), 0.1, Vector3(0, 0.94, 0.12), light)
			k.box(Vector3(1.04, 0.24, 0.22), 0.07, Vector3(0, 0.36, -0.58), dark)   # ariete
			for sx: float in [-1.0, 1.0]:   # corna piegate in avanti
				k.frustum(0.11, 0.07, 0.26, 6, Vector3(0.36 * sx, 0.92, -0.2), light, Basis(Vector3.BACK, -0.9 * sx))
				k.frustum(0.07, 0.0, 0.34, 6, Vector3(0.56 * sx, 1.08, -0.2), light, Basis(Vector3.RIGHT, -0.9))
			for i in range(3):
				k.frustum(0.09, 0.0, 0.3, 4, Vector3(0, 1.08, -0.05 + 0.2 * i), dark, Basis(Vector3.RIGHT, 0.35))
		"warden":
			k.box(Vector3(0.9, 0.6, 1.08), 0.12, Vector3(0, 0.54, 0))
			k.box(Vector3(0.62, 0.42, 0.56), 0.1, Vector3(0, 0.98, -0.1), light)
			k.box(Vector3(0.5, 0.24, 0.42), 0.06, Vector3(0, 0.92, 0.32), dark)
			for sx: float in [-1.0, 1.0]:   # spallacci a libro aperto
				k.box(Vector3(0.14, 0.58, 0.82), 0.05, Vector3(0.56 * sx, 0.88, 0.02), Color.WHITE, Basis(Vector3.BACK, -0.18 * sx))
				k.box(Vector3(0.08, 0.48, 0.72), 0.03, Vector3(0.65 * sx, 0.88, 0.02), Color(2.4, 2.0, 1.5), Basis(Vector3.BACK, -0.18 * sx))
			for i in range(5):   # corona
				var a := (float(i) - 2.0) * 0.5
				k.frustum(0.06, 0.0, 0.3 if i == 2 else 0.22, 4, Vector3(sin(a) * 0.26, 1.16, -0.12 - cos(a) * 0.16), Color(2.6, 2.0, 1.1))
		"thorn":   # un cinghiale di rovi
			k.box(Vector3(0.72, 0.6, 1.0), 0.18, Vector3(0, 0.52, 0.08))
			k.box(Vector3(0.52, 0.42, 0.42), 0.12, Vector3(0, 0.46, -0.5), light)
			for i in range(9):
				var a := i * 1.7
				k.frustum(0.07, 0.0, 0.42, 4, Vector3(sin(a) * 0.24, 0.74, 0.3 - 0.1 * i + 0.1), dark, Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, -sin(a) * 0.9))
			for sx: float in [-1.0, 1.0]:
				k.frustum(0.07, 0.0, 0.34, 5, Vector3(0.24 * sx, 0.36, -0.66), Color(2.2, 2.1, 1.6), Basis(Vector3.RIGHT, -0.8) * Basis(Vector3.BACK, -0.4 * sx))
				for z: float in [-0.28, 0.38]:
					k.frustum(0.1, 0.07, 0.3, 5, Vector3(0.26 * sx, 0.0, z), dark)
		"gull":   # un gabbiano di lamiera piegata
			k.box(Vector3(0.36, 0.32, 0.86), 0.12, Vector3(0, 0.9, 0))
			k.box(Vector3(0.28, 0.26, 0.3), 0.09, Vector3(0, 1.04, -0.46), light)
			k.frustum(0.07, 0.0, 0.32, 5, Vector3(0, 1.0, -0.58), Color(1.3, 0.85, 0.3), Basis(Vector3.RIGHT, -PI * 0.5))
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.72, 0.05, 0.42), 0.02, Vector3(0.48 * sx, 1.06, 0.0), light, Basis(Vector3.BACK, 0.35 * sx))
				k.box(Vector3(0.62, 0.05, 0.3), 0.02, Vector3(1.06 * sx, 1.1, 0.08), dark, Basis(Vector3.BACK, -0.25 * sx) * Basis(Vector3.UP, -0.25 * sx))
			k.box(Vector3(0.34, 0.05, 0.32), 0.02, Vector3(0, 0.94, 0.52), dark)
		"crab", "queen":   # un granchio incrostato: guscio largo, chele davanti
			k.frustum(0.62, 0.5, 0.18, 9, Vector3(0, 0.32, 0.02), light)
			k.frustum(0.6, 0.3, 0.32, 9, Vector3(0, 0.5, 0.02))
			for i in range(6):
				var a := TAU * i / 6.0
				k.frustum(0.09, 0.0, 0.26 + 0.08 * (i % 2), 4, Vector3(sin(a) * 0.3, 0.7, cos(a) * 0.3), Color(1.5, 1.6, 1.6), Basis(Vector3.BACK, -sin(a) * 0.5) * Basis(Vector3.RIGHT, cos(a) * 0.5))
			for sx: float in [-1.0, 1.0]:
				k.frustum(0.09, 0.08, 0.36, 6, Vector3(0.46 * sx, 0.46, -0.24), dark, Basis(Vector3.RIGHT, -1.2))
				k.box(Vector3(0.44, 0.52, 0.2), 0.09, Vector3(0.3 * sx, 0.5, -0.68), Color(1.4, 1.1, 1.05), Basis(Vector3.UP, 0.2 * sx))
				k.frustum(0.1, 0.0, 0.3, 5, Vector3(0.18 * sx, 0.72, -0.72), light, Basis(Vector3.BACK, 0.3 * sx))
			if k_kind == "queen":
				for i in range(7):
					var a := PI * (i / 6.0 - 0.5)
					k.frustum(0.08, 0.0, 0.5 - absf(i - 3.0) * 0.06, 5, Vector3(sin(a) * 0.3, 0.86, 0.1 - cos(a) * 0.12), Color(2.0, 2.0, 2.1), Basis(Vector3.BACK, -a * 0.35))
		"drowned":   # un palombaro vuoto, coperto d'alghe
			k.frustum(0.3, 0.38, 0.5, 9, Vector3(0, 0.12, 0))
			k.frustum(0.38, 0.22, 0.18, 9, Vector3(0, 0.62, 0), light)
			k.frustum(0.3, 0.3, 0.1, 10, Vector3(0, 0.78, 0), Color(2.0, 1.5, 0.8))
			k.frustum(0.24, 0.3, 0.2, 10, Vector3(0, 0.88, 0), Color(1.8, 1.4, 0.8))
			k.frustum(0.3, 0.12, 0.2, 10, Vector3(0, 1.08, 0), Color(1.8, 1.4, 0.8))
			for i in range(6):
				var a := TAU * i / 6.0 + 0.4
				k.box(Vector3(0.09, 0.5, 0.03), 0.0, Vector3(sin(a) * 0.38, 0.45, cos(a) * 0.38), Color(0.5, 1.1, 0.5), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.15))
			for sx: float in [-1.0, 1.0]:
				k.frustum(0.1, 0.12, 0.46, 6, Vector3(0.4 * sx, 0.66, -0.02), dark, Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.BACK, 0.3 * sx) * Basis(Vector3.RIGHT, PI * 0.8))
				k.box(Vector3(0.24, 0.16, 0.36), 0.05, Vector3(0.17 * sx, 0.08, -0.04), dark)
		"scribe":   # una tonaca di carta, un cappuccio, la penna piu' lunga di lui
			k.frustum(0.44, 0.26, 0.7, 9, Vector3(0, 0.1, 0))
			k.frustum(0.5, 0.42, 0.1, 9, Vector3(0, 0.04, 0), dark)
			k.frustum(0.3, 0.16, 0.2, 9, Vector3(0, 0.8, 0), light)
			k.frustum(0.24, 0.08, 0.4, 8, Vector3(0, 0.94, 0.02), light, Basis(Vector3.RIGHT, 0.25))
			k.frustum(0.17, 0.17, 0.03, 8, Vector3(0, 1.08, -0.14), Color(0.1, 0.1, 0.12), Basis(Vector3.RIGHT, -PI * 0.5))
			k.frustum(0.035, 0.02, 1.25, 5, Vector3(0.44, 0.12, -0.2), Color(2.2, 2.0, 1.5), Basis(Vector3.BACK, -0.16))
			k.box(Vector3(0.2, 0.62, 0.03), 0.01, Vector3(0.7, 1.32, -0.2), Color(2.6, 2.6, 2.6), Basis(Vector3.BACK, -0.3))
			k.box(Vector3(0.46, 0.34, 0.05), 0.02, Vector3(-0.32, 0.66, -0.34), Color(2.4, 2.3, 1.9), Basis(Vector3.RIGHT, -0.7))   # il foglio
			for i in range(3):
				k.box(Vector3(0.3, 0.02, 0.05), 0.0, Vector3(-0.32, 0.7 + 0.07 * (i - 1), -0.38 + 0.055 * (i - 1)), Color(0.3, 0.3, 0.4), Basis(Vector3.RIGHT, -0.7))
		"jelly":   # una campana di vetro soffiato e sette fili
			k.lathe(PackedVector2Array([Vector2(0.0, 0.62), Vector2(0.3, 0.6), Vector2(0.52, 0.54), Vector2(0.54, 0.68), Vector2(0.46, 0.9), Vector2(0.28, 1.06), Vector2(0, 1.12)]), 14, Vector3.ZERO, Color.WHITE, light)
			for i in range(7):
				var b := Basis(Vector3.UP, TAU * i / 7.0)
				k.frustum(0.05, 0.012, 0.5 + 0.12 * (i % 2), 5, b * Vector3(0.34, 0.6, 0), light, b * Basis(Vector3.BACK, PI - 0.16))
			k.frustum(0.14, 0.03, 0.42, 6, Vector3(0, 0.6, 0), dark, Basis(Vector3.BACK, PI))
		"mimic":   # identico a un forziere vero; i denti, chiuso, non si vedono
			k.box(Vector3(0.9, 0.46, 0.6), 0.05, Vector3(0, 0.25, 0))
			for sx: float in [-0.38, 0.38]:
				k.box(Vector3(0.14, 0.5, 0.66), 0.03, Vector3(sx, 0.25, 0), Color(0.65, 0.65, 0.65))
			for i in range(5):
				k.frustum(0.05, 0.0, 0.17, 4, Vector3(-0.3 + 0.15 * i, 0.44, -0.25), Color(4.5, 4.2, 3.4))
		"stag":   # il cervo: corpo di radici, un palco enorme
			k.box(Vector3(0.62, 0.56, 1.1), 0.16, Vector3(0, 0.78, 0.12))
			k.box(Vector3(0.34, 0.56, 0.34), 0.1, Vector3(0, 1.1, -0.42), Color.WHITE, Basis(Vector3.RIGHT, 0.45))
			k.box(Vector3(0.3, 0.28, 0.5), 0.09, Vector3(0, 1.36, -0.66), light)
			for sx: float in [-1.0, 1.0]:
				for z: float in [-0.3, 0.52]:
					k.frustum(0.09, 0.12, 0.6, 6, Vector3(0.23 * sx, 0.0, z), dark)
				var side := Basis(Vector3.BACK, -0.75 * sx)
				k.frustum(0.06, 0.05, 0.62, 5, Vector3(0.1 * sx, 1.44, -0.56), Color(1.7, 1.4, 0.95), side)
				var tip := Vector3(0.1 * sx, 1.44, -0.56) + side * Vector3(0, 0.6, 0)
				k.frustum(0.05, 0.0, 0.55, 5, tip, Color(1.7, 1.4, 0.95), Basis(Vector3.BACK, 0.25 * sx))
				k.frustum(0.045, 0.0, 0.42, 5, tip, Color(1.7, 1.4, 0.95), Basis(Vector3.BACK, -1.3 * sx))
				k.frustum(0.04, 0.0, 0.4, 5, tip.lerp(Vector3(0.1 * sx, 1.44, -0.56), 0.5), Color(1.7, 1.4, 0.95), Basis(Vector3.RIGHT, -1.0))
			for i in range(8):
				var a := i * 2.1
				k.frustum(0.08, 0.0, 0.36, 4, Vector3(sin(a) * 0.24, 1.0, -0.2 + 0.11 * i), Color(0.6, 0.85, 0.45), Basis(Vector3.BACK, -sin(a) * 0.9))
			k.frustum(0.11, 0.0, 0.1, 6, Vector3(0.12, 1.12, 0.3), Color(2.6, 1.0, 1.4))   # un fiore solo
		"vane":   # una banderuola: treppiede, asta, campanelle (la freccia gira a parte)
			for i in range(3):
				var b := Basis(Vector3.UP, TAU * i / 3.0)
				k.frustum(0.07, 0.05, 0.72, 5, b * Vector3(0, 0.0, 0.46), dark, b * Basis(Vector3.RIGHT, -0.62))
			k.frustum(0.24, 0.3, 0.2, 8, Vector3(0, 0.5, 0), light)
			k.frustum(0.3, 0.14, 0.24, 8, Vector3(0, 0.7, 0))
			k.frustum(0.06, 0.05, 0.6, 6, Vector3(0, 0.9, 0), dark)
			for i in range(4):
				var b := Basis(Vector3.UP, TAU * i / 4.0)
				k.box(Vector3(0.42, 0.04, 0.04), 0.0, b * Vector3(0.28, 0.98, 0), dark, b)
				k.frustum(0.1, 0.05, 0.13, 6, b * Vector3(0.48, 0.8, 0), Color(1.8, 1.5, 0.8))
		"captain":   # cappotto, spalline, tricorno; un'ancora al posto della mano
			k.frustum(0.46, 0.32, 0.62, 9, Vector3(0, 0.1, 0))
			k.frustum(0.32, 0.36, 0.26, 9, Vector3(0, 0.72, 0), light)
			k.frustum(0.2, 0.22, 0.24, 8, Vector3(0, 0.98, 0), Color(0.9, 1.2, 1.1))
			k.box(Vector3(0.84, 0.07, 0.62), 0.02, Vector3(0, 1.22, 0), dark)
			k.frustum(0.26, 0.2, 0.18, 8, Vector3(0, 1.24, 0), dark)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.42, 0.24, 0.06), 0.02, Vector3(0.24 * sx, 1.34, -0.24), dark, Basis(Vector3.UP, 0.5 * sx))
				k.box(Vector3(0.28, 0.08, 0.3), 0.03, Vector3(0.38 * sx, 0.96, 0), Color(2.6, 2.0, 0.9))
				k.frustum(0.1, 0.09, 0.42, 6, Vector3(0.42 * sx, 0.9, 0.0), Color.WHITE, Basis(Vector3.RIGHT, -2.3))
			k.box(Vector3(0.08, 0.7, 0.08), 0.02, Vector3(0.42, 0.56, -0.44), dark)
			k.box(Vector3(0.52, 0.09, 0.09), 0.02, Vector3(0.42, 0.24, -0.44), dark)
			k.box(Vector3(0.3, 0.07, 0.07), 0.02, Vector3(0.42, 0.8, -0.44), dark)
			for i in range(3):
				k.frustum(0.03, 0.03, 0.03, 6, Vector3(0, 0.4 + 0.18 * i, -0.4), Color(2.6, 2.0, 0.9), Basis(Vector3.RIGHT, -PI * 0.5))
		"blank":   # il vuoto: fogli bianchi che girano attorno a niente
			for i in range(9):
				var a := TAU * i / 9.0
				var y := 0.35 + 0.13 * (i * 4 % 9)
				k.box(Vector3(0.46, 0.62, 0.015), 0.0, Vector3(sin(a) * 0.46, y + 0.2, cos(a) * 0.46), Color.WHITE.darkened(0.05 * (i % 4)), Basis(Vector3.UP, a + 0.3) * Basis(Vector3.RIGHT, 0.25 * sin(i * 2.0)))
			k.frustum(0.0, 0.3, 0.5, 5, Vector3(0, 0.2, 0), Color(1.3, 1.3, 1.35))
			k.frustum(0.3, 0.0, 0.7, 5, Vector3(0, 0.7, 0), Color(1.3, 1.3, 1.35))
		_:   # guardiano: un elmo su ruote
			k.box(Vector3(0.86, 0.5, 1.06), 0.13, Vector3(0, 0.5, 0))
			k.box(Vector3(0.6, 0.34, 0.6), 0.12, Vector3(0, 0.86, 0.1), light)
			k.box(Vector3(0.1, 0.16, 0.66), 0.03, Vector3(0, 1.04, 0.1), dark)      # cresta
			k.box(Vector3(0.94, 0.12, 0.9), 0.04, Vector3(0, 0.36, 0), dark)
			k.frustum(0.05, 0.05, 0.3, 6, Vector3(0.24, 0.9, 0.36), dark)           # scarico
	return k.mesh()


static func _walker_eye(k_kind: String) -> Mesh:
	var k := MeshKit.new(true)
	match k_kind:
		"skitter":
			for sx: float in [-0.15, 0.15]:
				k.box(Vector3(0.13, 0.1, 0.1), 0.03, Vector3(sx, 0.62, -0.34))
		"shield":
			k.box(Vector3(0.3, 0.07, 0.06), 0.02, Vector3(0, 0.98, -0.08))
		"bomber":
			k.box(Vector3(0.34, 0.12, 0.08), 0.03, Vector3(0, 0.5, -0.42))
		"mender":
			k.frustum(0.1, 0.1, 0.05, 8, Vector3(0, 0.66, -0.2), Color.WHITE, Basis(Vector3.RIGHT, -PI * 0.5))
		"blot":
			for sx: float in [-0.13, 0.13]:
				k.frustum(0.07, 0.06, 0.05, 8, Vector3(sx, 0.52, -0.27), Color.WHITE, Basis(Vector3.RIGHT, -PI * 0.5))
		"eraser":
			for sx: float in [-0.22, 0.22]:
				k.box(Vector3(0.16, 0.2, 0.06), 0.03, Vector3(sx, 1.14, -0.31))
		"thorn":
			for sx: float in [-0.14, 0.14]:
				k.box(Vector3(0.1, 0.09, 0.06), 0.02, Vector3(sx, 0.58, -0.71))
		"gull":
			for sx: float in [-0.1, 0.1]:
				k.box(Vector3(0.07, 0.07, 0.06), 0.02, Vector3(sx, 1.1, -0.59))
		"crab", "queen":
			for sx: float in [-0.14, 0.14]:
				k.frustum(0.05, 0.06, 0.12, 6, Vector3(sx, 0.82, -0.3))
		"drowned":
			k.frustum(0.15, 0.13, 0.05, 10, Vector3(0, 1.0, -0.27), Color.WHITE, Basis(Vector3.RIGHT, -PI * 0.5))
		"stag":
			for sx: float in [-0.12, 0.12]:
				k.box(Vector3(0.08, 0.08, 0.1), 0.02, Vector3(sx, 1.42, -0.86))
		"vane":
			k.frustum(0.12, 0.1, 0.06, 8, Vector3(0, 0.82, -0.24), Color.WHITE, Basis(Vector3.RIGHT, -PI * 0.5))
		"captain":
			for sx: float in [-0.08, 0.08]:
				k.box(Vector3(0.09, 0.07, 0.06), 0.02, Vector3(sx, 1.1, -0.2))
		"blank":
			k.frustum(0.0, 0.11, 0.14, 6, Vector3(0, 0.62, -0.32))
			k.frustum(0.11, 0.0, 0.14, 6, Vector3(0, 0.76, -0.32))
		"scribe":
			for sx: float in [-0.07, 0.07]:
				k.box(Vector3(0.07, 0.07, 0.05), 0.02, Vector3(sx, 1.1, -0.2))
		"jelly":   # il nucleo, e un orlo che si vede da ogni lato
			k.frustum(0.0, 0.16, 0.16, 7, Vector3(0, 0.44, 0))
			k.frustum(0.16, 0.0, 0.16, 7, Vector3(0, 0.6, 0))
			k.frustum(0.57, 0.57, 0.04, 14, Vector3(0, 0.6, 0))
		"mimic":   # gli occhi nel buio, sotto il coperchio
			for sx: float in [-0.18, 0.18]:
				k.box(Vector3(0.12, 0.08, 0.06), 0.02, Vector3(sx, 0.5, 0.05))
		"dam":
			for sx: float in [-0.13, 0.13]:
				k.box(Vector3(0.13, 0.1, 0.08), 0.03, Vector3(sx, 1.14, -0.16))
		"beacon":
			k.frustum(0.2, 0.26, 0.2, 8, Vector3(0, 0.98, 0))
			k.frustum(0.26, 0.16, 0.18, 8, Vector3(0, 1.18, 0))
		"ringer":
			for sx: float in [-0.12, 0.12]:
				k.box(Vector3(0.12, 0.1, 0.08), 0.03, Vector3(sx, 0.78, -0.33))
		"zero":
			k.box(Vector3(0.36, 0.08, 0.08), 0.03, Vector3(0, 1.0, -0.22))
		"double":
			for sx: float in [-0.1, 0.1]:
				k.box(Vector3(0.09, 0.12, 0.05), 0.02, Vector3(sx, 0.84, -0.35))
		"brute":
			for sx: float in [-0.18, 0.18]:
				k.box(Vector3(0.2, 0.1, 0.1), 0.03, Vector3(sx, 0.72, -0.55), Color.WHITE, Basis(Vector3.BACK, sx * 1.6))
		"warden":
			k.box(Vector3(0.44, 0.09, 0.1), 0.03, Vector3(0, 1.02, -0.38))
			k.box(Vector3(0.09, 0.26, 0.1), 0.03, Vector3(0, 0.98, -0.39))
		_:
			k.box(Vector3(0.5, 0.11, 0.1), 0.03, Vector3(0, 0.6, -0.52))
	return k.mesh()


## Il coperchio del forziere falso: l'origine e' il cardine (dietro), i denti pendono davanti.
static func _mimic_lid() -> Mesh:
	var k := MeshKit.new(true)
	k.box(Vector3(0.94, 0.26, 0.64), 0.11, Vector3(0, 0.1, -0.3))
	for i in range(4):
		k.frustum(0.05, 0.0, 0.17, 4, Vector3(-0.23 + 0.153 * i, 0.02, -0.54), Color(4.5, 4.2, 3.4), Basis(Vector3.RIGHT, PI))
	return k.mesh()


## Due ruote dentate sullo stesso asse (l'origine e' l'asse: per farle girare basta ruotare il nodo).
static func _wheel_pair() -> Mesh:
	var k := MeshKit.new(true)
	var axle := Basis(Vector3.BACK, PI * 0.5)
	for sx: float in [-0.5, 0.5]:
		k.frustum(0.22, 0.22, 0.17, 10, Vector3(sx + 0.085, 0, 0), Color(0.5, 0.5, 0.55), axle)
		k.frustum(0.1, 0.1, 0.21, 6, Vector3(sx + 0.105, 0, 0), Color(1.5, 1.4, 1.3), axle)
		for i in range(6):
			var b := Basis(Vector3.RIGHT, TAU * i / 6.0)
			k.box(Vector3(0.18, 0.09, 0.1), 0.02, Vector3(sx, 0, 0) + b * Vector3(0, 0.22, 0), Color(0.35, 0.35, 0.4), b)
	return k.mesh()


## Coppia di zampe in diagonale (0: davanti a sinistra + dietro a destra; 1: l'altra).
static func _leg_pair(which: int) -> Mesh:
	var k := MeshKit.new(true)
	for e: Vector2 in ([Vector2(-1, -1), Vector2(1, 1)] if which == 0 else [Vector2(1, -1), Vector2(-1, 1)]):
		var hip := Vector3(0.26 * e.x, 0.06, 0.24 * e.y)
		var knee := Vector3(0.52 * e.x, 0.24, 0.42 * e.y)
		var foot := Vector3(0.66 * e.x, -0.4, 0.56 * e.y)
		for seg: Array in [[hip, knee, 0.06, 0.05], [knee, foot, 0.06, 0.015]]:
			var d: Vector3 = seg[1] - seg[0]
			k.frustum(seg[2], seg[3], d.length(), 5, seg[0], Color(1.1, 1.1, 1.15), Basis(Quaternion(Vector3.UP, d.normalized())))
	return k.mesh()


func _build_sentinel_model() -> void:
	_add_mesh(Fx.cached_mesh("enemy_sentinel", func() -> Mesh:
		var k := MeshKit.new(true)
		k.frustum(0.52, 0.46, 0.16, 8, Vector3.ZERO, Color(0.6, 0.6, 0.65))
		k.frustum(0.36, 0.26, 0.38, 8, Vector3(0, 0.16, 0))
		k.frustum(0.3, 0.44, 0.16, 8, Vector3(0, 0.54, 0), Color(1.35, 1.35, 1.35))
		k.frustum(0.44, 0.4, 0.2, 8, Vector3(0, 0.7, 0))
		k.frustum(0.4, 0.16, 0.24, 8, Vector3(0, 0.9, 0), Color(1.2, 1.2, 1.2))
		k.frustum(0.05, 0.0, 0.28, 4, Vector3(0, 1.12, 0), Color(0.6, 0.6, 0.65))
		k.frustum(0.13, 0.11, 0.2, 8, Vector3(0, 0.82, -0.32), Color(0.5, 0.5, 0.55), Basis(Vector3.RIGHT, -PI * 0.5))   # bocca da fuoco
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.08, 0.42, 0.34), 0.03, Vector3(0.44 * sx, 0.84, 0.08), Color(0.7, 0.7, 0.75), Basis(Vector3.BACK, -0.25 * sx))
		return k.mesh()), _body_mat, Vector3.ZERO)
	_add_mesh(Fx.cached_mesh("enemy_sentinel_eye", func() -> Mesh:
		var k := MeshKit.new(true)
		k.frustum(0.085, 0.07, 0.05, 8, Vector3(0, 0.82, -0.51), Color.WHITE, Basis(Vector3.RIGHT, -PI * 0.5))
		k.frustum(0.42, 0.42, 0.03, 8, Vector3(0, 0.885, 0))   # filo luminoso sotto la calotta: si vede da ogni lato
		return k.mesh()), _eye_mat, Vector3.ZERO)


## Vita ai modelli: ruote che girano, zampe che corrono, tremito mentre caricano, sguardo che vaga a riposo.
## Solo grafica (sul nodo _model): direzione di tiro, scala e collisioni non cambiano.
func _animate(delta: float) -> void:
	_anim_t += delta
	var sc: float = _cfg["scale"]
	var forward := -_visual.global_basis.z
	var speed := (velocity.x * forward.x + velocity.z * forward.z) / maxf(0.01, _visual.global_basis.z.length())
	if _wheels != null:
		_wheels.rotation.x = fmod(_wheels.rotation.x - speed * delta / (0.26 * sc), TAU)
	var moving := clampf(absf(speed) / 2.0, 0.0, 1.0)
	for i in range(_legs.size()):
		var ph := _anim_t * 22.0 + PI * i
		_legs[i].rotation = Vector3(sin(ph) * 0.3 * moving, 0.0, cos(ph) * 0.1 * moving)
		_legs[i].position.y = 0.42 + maxf(0.0, cos(ph)) * 0.1 * moving
	if kind == "double":
		var k := 1.0 - exp(-18.0 * delta)
		var pose := Vector3(-0.9, 0.25, 0.0)
		if state == State.WINDUP:
			pose = Vector3(0.1, -2.2, 0.0)
		elif state == State.ATTACK:
			pose = Vector3(0.0, 1.5, 0.0)
		_core.rotation = _core.rotation.lerp(pose, k)
		_model.scale = Vector3.ONE * sc * (0.8 if _dodge_t > 0.0 else 1.0)
	elif _core != null:
		_core.rotation.y = fmod(_anim_t * (3.5 if enraged else 1.2), TAU)
		_core.position.y = 1.22 + sin(_anim_t * 2.0) * 0.05
	if kind == "blot":   # pozzanghera quando striscia, gobba quando esce
		var down := submerged()
		var kk := 1.0 - exp(-16.0 * delta)
		_model.scale = _model.scale.lerp(Vector3(1.35, 0.12, 1.35) * sc if down else Vector3(0.95, 1.1, 0.95) * sc, kk)
	elif kind == "eraser":
		_visual.position.y = 0.25 + sin(_anim_t * 2.2) * 0.12
	elif kind == "gull":   # in quota mentre gira, rasoterra quando si butta o riprende fiato
		var high := 0.75 if state in [State.IDLE, State.CHASE, State.WINDUP] else -0.45
		_visual.position.y = lerpf(_visual.position.y, high + sin(_anim_t * 5.0) * 0.08, 1.0 - exp(-9.0 * delta))
	elif kind == "jelly":
		_visual.position.y = 0.12 + sin(_anim_t * 2.4) * 0.12
		var pulse := sin(_anim_t * (16.0 if state in [State.WINDUP, State.ATTACK] else 3.4)) * 0.07
		_model.scale = Vector3(1.0 + pulse, 1.0 - pulse, 1.0 + pulse) * sc * (1.15 if state == State.ATTACK else 1.0)
	elif kind == "scribe":
		_visual.position.y = 0.06 + sin(_anim_t * 3.0) * 0.05
	elif kind == "mimic":
		var gape := 0.0
		match state:
			State.IDLE: gape = maxf(0.0, sin(_anim_t * 0.9) - 0.93) * 1.6   # respira
			State.WINDUP: gape = 1.25
			State.ATTACK: gape = 0.0
			_: gape = 0.35 + 0.3 * absf(sin(_anim_t * 9.0))
		_lid.rotation.x = lerpf(_lid.rotation.x, gape, 1.0 - exp(-20.0 * delta))
	elif kind == "blank":
		_visual.position.y = 0.2 + sin(_anim_t * 1.7) * 0.15
	if _spinner != null:
		_spinner.rotation.y = fmod(_spinner.rotation.y + delta * (11.0 if state == State.WINDUP else (5.0 if enraged else 2.0)), TAU)
	var pitch := 0.0
	var yaw := 0.0
	var shiver := 0.0
	match state:
		State.IDLE:
			yaw = sin(_anim_t * 0.7 + spawn_position.x) * 0.4 if kind != "mimic" else 0.0
		State.WINDUP:
			var k := clampf(_t / float(_cfg["windup"]), 0.0, 1.0)
			pitch = 0.2 * k if kind != "sentinel" else 0.0
			shiver = sin(_anim_t * 70.0) * 0.03 * k
		State.ATTACK:
			pitch = -0.22
		State.RECOVER:
			pitch = -0.1 * maxf(0.0, 1.0 - _t * 2.5)
		State.STAGGER:
			pitch = 0.3
			if _stun > 0.0:   # stordito: barcolla
				yaw = sin(_anim_t * 9.0) * 0.35
	var f := 1.0 - exp(-14.0 * delta)
	_model.rotation.x = lerpf(_model.rotation.x, pitch, f)
	_model.rotation.y = lerpf(_model.rotation.y, yaw, f * 0.4)
	_model.position = Vector3(shiver, absf(sin(_anim_t * 11.0)) * 0.035 * moving, 0.0)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if global_position.y < FALL_Y and kind not in FLYERS:
		_die()   # spinto o caduto nel vuoto: il santuario lo ripristina come tutti gli altri
		return
	if _robot != null and (target == null or not is_instance_valid(target)):
		target = _robot
	if state == State.IDLE and target != null and (is_on_floor() or kind in FLYERS) and global_position.distance_squared_to(target.global_position) > SLEEP_DIST * SLEEP_DIST:
		_model.visible = false
		return
	_t += delta
	_cull_t -= delta
	if _cull_t <= 0.0 and target != null:
		# Lontano dal robot (e quindi fuori dall'inquadratura) il modello non si disegna: niente draw call ne' ombre.
		_cull_t = 0.25
		_model.visible = global_position.distance_squared_to(target.global_position) < CULL_DIST * CULL_DIST
	if kind in FLYERS:
		velocity.y = (spawn_position.y - global_position.y) * 4.0   # si libra: i buchi che fa non sono un problema suo
	elif is_on_floor():
		velocity.y = maxf(velocity.y, -1.0)
	else:
		velocity.y -= GRAVITY * delta

	var to := Vector3.ZERO
	var dist := INF
	if target != null and not bool(target.call("is_dead")):
		to = target.global_position - global_position
		var dy := to.y
		to.y = 0.0
		dist = to.length() if absf(dy) < LEVEL_DY else INF
	var dir := to.normalized() if dist < INF and dist > 0.001 else Vector3.ZERO
	var sentinel := kind in ["sentinel", "beacon"]
	_tick_queue(delta)
	if folded:
		_damp(delta, 30.0)
		move_and_slide()
		if dist < UNFOLD_DIST:
			unfold()
		return
	if kind == "mender" and state in [State.CHASE, State.RECOVER]:
		_tick_mender(delta, dir, dist)
		return
	if kind == "scribe":
		_blink_cd -= delta
		if state in [State.CHASE, State.RECOVER] and dist < BLINK_DIST and _blink_cd <= 0.0 and _blink(dir):
			return
	if kind == "double":
		_dodge_cd -= delta
		_dodge_t -= delta
		if _dodge_t > 0.0:
			velocity.x = _dodge_dir.x * 10.0
			velocity.z = _dodge_dir.z * 10.0
			move_and_slide()
			_animate(delta)
			return
		if state in [State.CHASE, State.WINDUP] and _pattern != "heavy" and _dodge_cd <= 0.0 and dist < 3.0 and _target_swings():
			_dodge_cd = DODGE_COOLDOWN
			_dodge_t = DODGE_TIME
			_dodge_dir = dir.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
			_enter(State.CHASE)
			Audio.play(&"roll", global_position, -2.0, 0.8)
			return

	match state:
		State.IDLE:
			_damp(delta, 30.0)
			if dist < float(_cfg["aggro"]) and _aware(delta) and not _waits_turn(dist):
				_enter(State.CHASE)
		State.CHASE:
			if dist > float(_cfg["deaggro"]) or (not _aware(delta) and _unseen > FORGET_AFTER):
				_enter(State.IDLE)
			elif sentinel:
				# Immobile: osserva e, con linea di vista libera, inizia a mirare.
				_damp(delta, 40.0)
				_face(dir, delta)
				if dist <= SENTINEL_RANGE and _has_line_of_sight():
					_enter(State.WINDUP)
			else:
				_face(dir, delta)
				velocity.x = dir.x * float(_cfg["speed"])
				velocity.z = dir.z * float(_cfg["speed"])
				if kind == "gull" and dist < 4.0:   # gira attorno, poi si butta
					var around := dir.cross(Vector3.UP) * _side
					velocity.x = around.x * float(_cfg["speed"]) - dir.x * (3.4 - dist)
					velocity.z = around.z * float(_cfg["speed"]) - dir.z * (3.4 - dist)
				elif kind in ["crab", "queen"] and dist < 5.0:   # avanza di traverso
					var across := (dir + dir.cross(Vector3.UP) * _side * 0.9).normalized()
					velocity.x = across.x * float(_cfg["speed"])
					velocity.z = across.z * float(_cfg["speed"])
				var trigger := float(_cfg["trigger"])
				if kind == "gull" and _t < 0.8:
					trigger = 0.0
				if _next_pattern() not in ["", "lunge"]:
					trigger = RANGED_TRIGGER   # onde e bombe partono anche da lontano
				if kind in ["bomber", "scribe"]:   # tiene le distanze
					trigger = 8.0
					if dist < 4.0:
						velocity.x = -dir.x * float(_cfg["speed"])
						velocity.z = -dir.z * float(_cfg["speed"])
						if _t < 1.1:   # indietreggia un attimo prima di riprovare a lanciare
							trigger = 0.0
				if kind == "warden" and enraged and _attacks % 2 == 1:
					trigger = NOVA_TRIGGER   # la nova parte anche da lontano
				if dist < trigger and (_next_pattern() in ["", "lunge"] or _seen):   # niente bombe e onde da dietro un muro
					_enter(State.WINDUP)
		State.WINDUP:
			var windup: float = _cfg["windup"]
			_damp(delta, 40.0)
			if _t < windup * 0.7 and dir != Vector3.ZERO:
				_face(dir, delta)
				_lock_dir = dir
				if sentinel:
					# Mira in 3D: dal "muso" al petto del bersaglio, cosi' funziona anche su rampe e dislivelli.
					_lock_aim = (target.global_position + Vector3(0, 0.8, 0) - (global_position + Vector3(0, 0.9, 0))).normalized()
			var k := clampf(_t / windup, 0.0, 1.0)
			_eye_mat.emission_energy_multiplier = lerpf(2.0, 9.0, k)
			_visual.scale = Vector3(1.0, lerpf(1.0, 0.8, k), 1.0) if not sentinel else Vector3.ONE
			if kind == "sentinel":
				_update_aim_line()
			if _t >= windup:
				if kind == "sentinel":
					_fire()
					_enter(State.RECOVER)
				elif PATTERN_CFG.has(_pattern) and _pattern != "charge":
					_release_pattern()
					_enter(State.RECOVER)
				elif _pattern == "nova":
					_fire_nova()
					_enter(State.RECOVER)
				else:
					_enter(State.ATTACK)
		State.ATTACK:
			velocity.x = _lock_dir.x * float(_cfg["lunge_speed"])
			velocity.z = _lock_dir.z * float(_cfg["lunge_speed"])
			if not _hit_done and dist < float(_cfg["hit_range"]):
				_hit_done = true
				if target.has_method("try_parry") and bool(target.call("try_parry", global_position)):
					parried()
				else:
					target.call("take_damage", _blow(), global_position)
			if bool(_cfg.get("armor", false)) and state == State.ATTACK:   # i grossi travolgono i loro: farli scontrare conviene
				for n: Node in get_tree().get_nodes_in_group("enemies"):
					if n != self and bool(n.get("alive")) and n not in _ran_over and not bool(n.get("folded")) and str(n.get("kind")) not in BOSSES and (n as Node3D).global_position.distance_to(global_position) < 1.0 * float(_cfg["scale"]) + 0.45:
						_ran_over.append(n)
						n.call("take_damage", 1, global_position, true)
			if state == State.ATTACK and (kind == "thorn" or _pattern == "charge") and _t > 0.12 and is_on_wall() and dist > 1.6:
				stun(1.6)   # a testa bassa contro un tronco
				_exposed = true
				Audio.play(&"boom", global_position, -6.0, 1.3)
				Fx.add_trauma(0.35)
			elif state == State.ATTACK and _t >= float(_cfg["lunge_time"]):
				_enter(State.RECOVER)
		State.RECOVER:
			_damp(delta, 35.0)
			if _t >= float(_cfg["recover"]):
				_enter(State.CHASE)
		State.STAGGER:
			_damp(delta, 14.0)
			if _t >= maxf(_stun, float(_cfg["stagger"])):
				_enter(State.CHASE)

	_mind_the_edge()
	move_and_slide()
	if arena.has_area():
		global_position.x = clampf(global_position.x, arena.position.x, arena.end.x)
		global_position.z = clampf(global_position.z, arena.position.y, arena.end.y)
	if _model.visible:
		_animate(delta)


## Nessuno cammina nel vuoto da solo: sul bordo ci si ferma. I colpi del robot (e la carica di un Rovo) possono ancora buttarci chiunque non sia un boss.
func _mind_the_edge() -> void:
	if global_position.z < ISLES_Z or kind in FLYERS or not is_on_floor():   # solo sulle isole: altrove l'equilibrio e' misurato senza
		return
	var boss := kind in BOSSES
	if not boss and state != State.CHASE:
		return
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length_squared() < 0.04:
		return
	if _floor_ahead(v):
		return
	if state == State.CHASE:   # costeggia il bordo, cosi' gira gli angoli e trova i ponti
		for a: float in [0.6, -0.6, 1.2, -1.2]:
			var w := v.rotated(Vector3.UP, a * (1.0 if _side >= 0.0 else -1.0))
			if _floor_ahead(w):
				velocity.x = w.x
				velocity.z = w.z
				return
	velocity.x = 0.0
	velocity.z = 0.0
	_side = -_side


func _floor_ahead(v: Vector3) -> bool:
	var probe := global_position + v.normalized() * (0.55 + v.length() * 0.05) + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(probe, probe + Vector3(0, -1.9, 0))
	q.exclude = [get_rid(), target.get_rid()] if target != null else [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _next_pattern() -> String:
	var plan: Array = PLANS.get(kind, [])
	return "" if plan.is_empty() else str(plan[_attacks % plan.size()])


func _tick_queue(delta: float) -> void:
	for q: Dictionary in _queue.duplicate():
		q["t"] -= delta
		if q["t"] <= 0.0:
			_queue.erase(q)
			(q["do"] as Callable).call()


## Le mosse speciali: onde, ventagli, spirali e bombe. Quelle in piu' tempi finiscono nella coda (uno stordimento la svuota).
func _release_pattern() -> void:
	match _pattern:
		"ring":
			_wave()
		"erase":
			if get_parent().has_method("erase_floor"):
				get_parent().erase_floor(target.global_position, 4 if enraged else 3)
		"roots":   # spuntoni che inseguono il robot: ci si salva continuando a muoversi
			for i in range(7 if enraged else 5):
				_queue.append({"t": 0.3 * i, "do": func() -> void: _spike(target.global_position, 0.75)})
		"line":   # una riga scritta in fretta: corre dritta, ci si salva di lato
			var way := _aim_at_target()
			var from := global_position
			for i in range(6):
				var at := from + way * (1.6 + 1.35 * i)
				_queue.append({"t": 0.11 * i, "do": func() -> void: _spike(at, 0.7)})
		"chase":
			for i in range(3):
				_queue.append({"t": 0.4 * i, "do": func() -> void: _spike(target.global_position, 0.8)})
		"crown":   # un cerchio di spuntoni attorno al robot, poi uno al centro: bisogna uscire da un varco
			var mid := target.global_position
			var skip := randi() % 7
			for i in range(7):
				if i != skip:
					var a := TAU * i / 7.0
					_spike(mid + Vector3(sin(a), 0, cos(a)) * 2.3, 1.0)
			_queue.append({"t": 0.45, "do": func() -> void: _spike(mid, 1.0)})
			if enraged:
				_queue.append({"t": 1.1, "do": func() -> void: _spike(target.global_position, 0.8)})
		"gust":
			if get_parent().has_method("gust"):
				get_parent().gust(self, 1.5 if enraged else 1.2)
			Audio.play(&"swing2", global_position, 3.0, 0.35)
			_queue.append({"t": 1.0, "do": func() -> void:
				for a: float in [-0.5, -0.17, 0.17, 0.5]:
					_shoot(_aim_at_target().rotated(Vector3.UP, a), 6.5)})
		"rings":
			for i in range(3):
				_queue.append({"t": 0.55 * i, "do": _wave})
		"volley":
			for burst in range(3 if enraged else 2):
				_queue.append({"t": 0.38 * burst, "do": func() -> void:
					var aim := _aim_at_target()
					for a: float in [-0.32, 0.0, 0.32]:
						_shoot(aim.rotated(Vector3.UP, a), 7.0)})
		"spiral":
			_spin = randf() * TAU
			for i in range(22 if enraged else 16):
				_queue.append({"t": 0.1 * i, "do": func() -> void:
					_spin += 0.62
					_shoot(Vector3(sin(_spin), 0, cos(_spin)), 5.5)
					_shoot(Vector3(-sin(_spin), 0, -cos(_spin)), 5.5)})
		"bomb":
			_lob(Vector3.ZERO)
		"bombs":
			for i in range(4 if enraged else 3):
				_queue.append({"t": 0.28 * i, "do": func() -> void:
					_lob(Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)) if i > 0 else Vector3.ZERO)})


## Lo Scriba si cancella e ricompare a qualche passo, nella stessa stanza: dietro di se' o di lato, mai oltre un muro o nel vuoto.
func _blink(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.6, 0)
	var side := 1.0 if randf() < 0.5 else -1.0
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.0, -2.0]:
		var way := (-dir).rotated(Vector3.UP, a * side)
		for far: float in [4.6, 3.2]:
			var to := from + way * far
			var q := PhysicsRayQueryParameters3D.create(from, to + way * 0.6)
			q.exclude = [get_rid(), target.get_rid()]
			if not space.intersect_ray(q).is_empty():
				continue
			var ok := true
			for off: Vector3 in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + off, to + off + Vector3(0, -0.9, 0)))
				ok = ok and not down.is_empty() and absf((down["position"] as Vector3).y - global_position.y) < 0.2
			if not ok:
				continue
			_blink_cd = BLINK_COOLDOWN
			Fx.burst(from, Color(0.25, 0.2, 0.35), 22, 1.0)
			Audio.play(&"page_close", global_position, 0.0, 1.4)
			global_position += way * far
			velocity = Vector3.ZERO
			reset_physics_interpolation()
			Fx.burst(global_position + Vector3(0, 0.6, 0), Color(0.25, 0.2, 0.35), 22, 1.0)
			_enter(State.CHASE)
			return true
	return false


# --- La Sagoma (decoy.gd) ------------------------------------------------------------------------------------

## Una Sagoma a portata: i nemici comuni la preferiscono al robot. I guardiani, e chi sta fermo da forziere, non ci cascano.
func lure(paper: Node3D, reach: float) -> void:
	if not alive or folded or target == null or fooled() or kind in BOSSES or (kind == "mimic" and state == State.IDLE):
		return
	var d := paper.global_position - global_position
	if absf(d.y) > LEVEL_DY or Vector2(d.x, d.z).length() > reach:
		return
	_robot = target
	target = paper


func forget(paper: Node3D) -> void:
	if target == paper:
		target = _robot


func fooled() -> bool:
	return target != null and target.is_in_group("decoys")


func _spike(at: Vector3, delay: float) -> void:
	var s := Node3D.new()
	s.set_script(SpikeScript)
	s.target = target
	s.delay = delay
	s.color = {"stag": Color(0.55, 0.9, 0.4), "queen": Color(1.0, 0.85, 0.9), "scribe": Color(0.3, 0.24, 0.42)}.get(kind, Color(0.95, 0.95, 1.0))
	s.position = Vector3(at.x, spawn_position.y, at.z)
	get_parent().add_child(s)


func _aim_at_target() -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.01 else _lock_dir


func _shoot(dir: Vector3, spd: float) -> void:
	var shot := Node3D.new()
	shot.set_script(ProjectileScript)
	shot.direction = dir
	shot.speed = spd
	shot.damage = 1
	shot.target = target
	shot.shooter_rid = get_rid()
	get_parent().add_child(shot)
	shot.global_position = global_position + Vector3(0, 0.9, 0) + dir * (0.6 * float(_cfg["scale"]) + 0.2)
	Audio.play(&"shot", global_position, -5.0, 1.2)


func _wave() -> void:
	var w := Node3D.new()
	w.set_script(ShockwaveScript)
	w.target = target
	w.color = Color(0.75, 0.6, 1.0) if kind == "ringer" else Color(0.6, 0.85, 1.0)
	get_parent().add_child(w)
	w.global_position = global_position + Vector3(0, 0.12, 0)
	if kind == "ringer":
		Audio.play(&"parry", global_position, 0.0, 0.3)
	else:
		Audio.play(&"boom", global_position, -6.0, 1.5)
	Fx.add_trauma(0.25)


## Una bomba ad arco verso il robot (piu' uno scarto): il cerchio a terra dice dove cadra'.
func _lob(offset: Vector3) -> void:
	var from := global_position + Vector3(0, 1.1 * float(_cfg["scale"]), 0)
	var to := target.global_position + offset
	const FLY := 0.85
	var b := Node3D.new()
	b.set_script(BombScript)
	b.velocity = Vector3((to.x - from.x) / FLY, (to.y + 0.2 - from.y) / FLY + 0.5 * BombScript.GRAVITY * FLY, (to.z - from.z) / FLY)
	b.exclude = [get_rid()] as Array[RID]
	b.landing = to
	if get_parent().has_method("hostile_blast"):
		b.exploded.connect(get_parent().hostile_blast)
	b.position = from
	get_parent().add_child(b)
	Audio.play(&"swing2", global_position, -4.0, 0.7)


## Il Rammendatore: sta vicino a un compagno ferito e lontano dal robot.
func _tick_mender(delta: float, dir: Vector3, dist: float) -> void:
	if dist > float(_cfg["deaggro"]):
		_enter(State.IDLE)
	_heal_t -= delta
	if _heal_t <= 0.0:
		_heal_t = 1.5
		_ally = null
		var best := 9.0
		for n: Node in get_tree().get_nodes_in_group("enemies"):
			var d := (n as Node3D).global_position.distance_to(global_position)
			if n != self and str(n.get("kind")) not in BOSSES and bool(n.get("alive")) and int(n.get("hp")) < int(n.get("max_hp")) and d < best:
				best = d
				_ally = n
		if _ally != null and best < 4.5:
			_ally.call("mend", 1)
			Audio.play(&"heal", global_position, -9.0, 1.5)
	var move := Vector3.ZERO
	if dist < 4.5:
		move = -dir
		if is_on_wall():   # con le spalle al muro scivola di lato
			move = dir.cross(Vector3.UP)
	elif _ally != null and is_instance_valid(_ally) and _ally.global_position.distance_to(global_position) > 3.0:
		move = (_ally.global_position - global_position).normalized()
	_face(dir, delta)
	velocity.x = move_toward(velocity.x, move.x * float(_cfg["speed"]), 20.0 * delta)
	velocity.z = move_toward(velocity.z, move.z * float(_cfg["speed"]), 20.0 * delta)
	move_and_slide()
	if _model.visible:
		_animate(delta)


## Un guardiano non si butta nella mischia: finche' il robot combatte con altri resta a guardare, se non gli si va addosso.
## (Nell'Archivio arrivava insieme a sentinelle e guardiani, e chi inizia non ne usciva piu'.)
func _waits_turn(dist: float) -> bool:
	if kind not in BOSSES or dist < 4.5 or hp < max_hp:
		return false
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if n != self and bool(n.get("alive")) and int(n.get("state")) != State.IDLE and str(n.get("kind")) not in BOSSES and str(n.get("kind")) != "mender" and (n as Node3D).global_position.distance_to(target.global_position) < 12.0:
			return true
	return false


## Quanto toglie il colpo in mischia. Il colpo pesante di un nemico comune non finisce chi ha ancora due cuori (tranne a Difficile):
## resta il tempo di allontanarsi e bere. I guardiani non fanno sconti.
func _blow() -> int:
	var d := int(_cfg["damage"])
	if d == 2 and kind not in BOSSES and int(target.get("hp")) == 2 and Settings.difficulty() != "hard":
		return 1
	return d


## Riceve le cure di un Rammendatore.
func mend(amount: int) -> void:
	if kind in BOSSES:   # i guardiani non si ricuciono: nella seconda arena rendeva lo scontro interminabile
		return
	if not alive or hp >= max_hp:
		return
	hp = mini(max_hp, hp + amount)
	Fx.burst(global_position + Vector3(0, 1.0, 0), Color(0.5, 1.0, 0.65), 12, 0.6)


## La macchia e' sotto il foglio: non si colpisce (e non colpisce) finche' non esce.
func submerged() -> bool:
	return kind == "blot" and state in [State.IDLE, State.CHASE]


## Lo scudo regge? Solo davanti, e non mentre recupera o e' stordito.
func _guards(from_pos: Vector3) -> bool:
	if kind == "jelly":
		return state == State.ATTACK   # accesa: da ogni lato
	if not bool(_cfg.get("guard", false)) or state in [State.STAGGER, State.RECOVER]:
		return false
	var d := from_pos - global_position
	d.y = 0.0
	return d.length_squared() < 0.01 or (-_visual.global_basis.z).normalized().dot(d.normalized()) > 0.25


## Il robot ha appena iniziato un fendente semplice? (quello caricato lo coglie di sorpresa)
func _target_swings() -> bool:
	return target != null and target.get("state") == target.State.ATTACK and not bool(target.get("heavy")) and float(target.get("_state_time")) < 0.12


## Schema d'attacco dell'altro Cartografo: rapido, rapido, caricato (e da infuriato anche l'anello di proiettili).
func _plan_double() -> void:
	var n := _attacks % (4 if enraged else 3)
	_attacks += 1
	_pattern = ["quick", "quick", "heavy", "nova"][n]
	_cfg = KINDS["double"].duplicate()
	var haste := 0.85 if enraged else 1.0
	match _pattern:
		"quick":
			_cfg["windup"] = 0.42 * haste
			_cfg["recover"] = (0.3 if n == 0 else 1.15) * haste
		"heavy":
			_cfg.merge({"windup": 1.0 * haste, "damage": 2, "hit_range": 2.3, "lunge_speed": 15.0, "recover": 1.65, "armor": true}, true)
		"nova":
			_cfg.merge({"windup": 0.9, "recover": 1.1}, true)


func _enter(new_state: State) -> void:
	state = new_state
	if new_state == State.STAGGER:
		_queue.clear()
	if new_state != State.STAGGER:
		_stun = 0.0
		_exposed = false
	_t = 0.0
	_hit_done = false
	_warn.visible = new_state == State.WINDUP
	if new_state == State.WINDUP:
		if kind == "warden":
			_pattern = "nova" if (enraged and _attacks % 2 == 1) else "lunge"
			_attacks += 1
			_warn.scale = Vector3.ONE * (2.3 if _pattern == "nova" else 1.0)
		elif PLANS.has(kind):
			_pattern = _next_pattern()
			_attacks += 1
			_cfg = KINDS[kind].duplicate()
			_cfg.merge(PATTERN_CFG.get(_pattern, {}), true)
			if enraged:
				_cfg["windup"] = float(_cfg["windup"]) * 0.85
				_cfg["recover"] = float(_cfg["recover"]) * (0.6 if kind == "blank" and hp * 4 <= max_hp else 0.85)
			_warn.scale = Vector3.ONE * (1.0 if _pattern == "lunge" else 1.6)
		elif kind == "double":
			_plan_double()
			_warn.scale = Vector3.ONE * {"quick": 1.0, "heavy": 1.35, "nova": 2.6}[_pattern]
		Audio.play(&"enemy_windup", global_position, -2.0, float(_cfg["pitch"]))
	elif new_state == State.ATTACK:
		_ran_over.clear()
		Audio.play(&"enemy_lunge", global_position, 0.0, 0.8 if kind == "brute" else 1.0)
	if new_state != State.WINDUP:
		_eye_mat.emission_energy_multiplier = 8.0 if kind == "jelly" and new_state == State.ATTACK else 2.0
		_visual.scale = Vector3.ONE


func _damp(delta: float, rate: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, rate * delta)
	velocity.z = move_toward(velocity.z, 0.0, rate * delta)


func _face(dir: Vector3, delta: float) -> void:
	if dir == Vector3.ZERO:
		return
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))


## C'e' una linea di vista libera tra l'"occhio" della sentinella e il robot?
func _has_line_of_sight() -> bool:
	if target == null:
		return false
	var from := global_position + Vector3(0, 0.9, 0)
	var to := target.global_position + Vector3(0, 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid(), target.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Si accorge del robot solo se lo vede: un muro in mezzo basta a non svegliare la stanza accanto. Gli altri nemici non coprono.
func _aware(delta: float) -> bool:
	_look_t -= delta
	_unseen = 0.0 if _seen else _unseen + delta
	if _look_t > 0.0:
		return _seen
	_look_t = LOOK_EVERY
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), target.global_position + Vector3(0, 1.0, 0))
	q.exclude = [get_rid(), target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_seen = hit.is_empty() or (hit["collider"] as Node).is_in_group("enemies")
	return _seen


func _update_aim_line() -> void:
	# La linea parte dalla sentinella e segue la direzione di tiro; si "blocca" quando il tiro e' fissato.
	_warn.rotation.y = atan2(-_lock_dir.x, -_lock_dir.z)
	_warn.position = _lock_dir * (SENTINEL_RANGE * 0.5) + Vector3(0, 0.04, 0)


func _fire() -> void:
	var shot := Node3D.new()
	shot.set_script(ProjectileScript)
	shot.direction = _lock_aim
	shot.damage = int(_cfg["damage"])
	shot.target = target
	shot.shooter_rid = get_rid()
	get_parent().add_child(shot)
	shot.global_position = global_position + Vector3(0, 0.9, 0) + _lock_aim * 0.6
	Audio.play(&"shot", global_position)
	Fx.burst(shot.global_position, Color(1.0, 0.6, 0.3), 8, 0.6)


## Anello di proiettili in tutte le direzioni (orizzontali). Si schiva col rotolo o passando tra l'uno e l'altro.
func _fire_nova() -> void:
	var offset := randf() * TAU
	for i in range(NOVA_SHOTS):
		var a := offset + TAU * float(i) / float(NOVA_SHOTS)
		var dir := Vector3(sin(a), 0.0, cos(a))
		var shot := Node3D.new()
		shot.set_script(ProjectileScript)
		shot.direction = dir
		shot.speed = NOVA_SPEED
		shot.damage = 1
		shot.target = target
		shot.shooter_rid = get_rid()
		get_parent().add_child(shot)
		shot.global_position = global_position + Vector3(0, 0.9, 0) + dir * 1.5
	Audio.play(&"shot", global_position, 3.0, 0.6)
	Fx.burst(global_position + Vector3(0, 0.9, 0), Color(1.0, 0.65, 0.2), 20, 1.2)
	Fx.add_trauma(0.3)


func _enrage() -> void:
	enraged = true
	_cfg = _cfg.duplicate()
	_cfg["speed"] = float(_cfg["speed"]) * 1.3
	_cfg["recover"] = float(_cfg["recover"]) * 0.7
	_cfg["windup"] = float(_cfg["windup"]) * 0.85
	_eye_mat.albedo_color = Color(1.0, 0.2, 0.15)
	_eye_mat.emission = Color(1.0, 0.2, 0.15)
	Audio.play(&"enemy_windup", global_position, 2.0, 0.4)
	Fx.add_trauma(0.6)
	Fx.burst(global_position + Vector3(0, 1.0, 0), Color(1.0, 0.3, 0.2), 30, 1.5)


## Sparisce senza effetti (ripristino di un salvataggio in cui e' gia' stato sconfitto).
func vanish() -> void:
	alive = false
	state = State.DEAD
	_warn.visible = false
	_col.set_deferred("disabled", true)
	_visual.visible = false


## Interrompe qualunque azione (anche di chi ha la corazza) e lascia il nemico inerme per `secs`.
func stun(secs: float) -> void:
	if not alive:
		return
	_enter(State.STAGGER)
	_stun = secs


## Il robot ha parato lo scatto: stordito a lungo, spinto indietro e scoperto per un colpo.
func parried() -> void:
	stun(1.0 if kind in BOSSES and kind != "double" else 1.5)
	_exposed = true
	velocity = -_lock_dir * 5.0


## Il rampino trascina verso `pos` i nemici leggeri. Ritorna false se e' troppo pesante (o una torretta).
func pull_to(pos: Vector3) -> bool:
	if not alive or kind in HEAVY_KINDS:
		return false
	var d := pos - global_position
	d.y = 0.0
	stun(0.9)
	velocity = d.normalized() * sqrt(28.0 * maxf(0.0, d.length() - 1.4))   # con l'attrito dello stordimento si ferma li' davanti
	return true


## `heavy`: colpo caricato o bomba, rompe la corazza.
func take_damage(amount: int, from_pos: Vector3, heavy := false) -> void:
	if not alive or _dodge_t > 0.0 or (submerged() and not heavy):
		return
	if not heavy and _guards(from_pos):
		Fx.burst(global_position + (from_pos - global_position).normalized() * 0.7 + Vector3(0, 0.8, 0), Color(0.9, 0.88, 0.75), 10, 0.8)
		Audio.play(&"parry", global_position, -8.0, 0.6)
		var hand := _robot if fooled() else target
		if kind == "jelly" and hand != null and hand.global_position.distance_to(global_position) < 2.6:
			hand.call("take_damage", 1, global_position)   # chi la tocca si scotta
		return
	if folded:   # colto nel sonno
		amount += 1
		unfold()
	if _exposed:
		_exposed = false
		amount += 1
	hp = maxi(0, hp - amount)
	if kind in BOSSES and not enraged and hp > 0 and hp <= max_hp / 2:
		_enrage()
	_flash()
	# Corazza: chi ha "armor" non si interrompe mentre carica o scatta (altrimenti basterebbe martellare il tasto
	# per bloccarlo per sempre e batterlo senza mai farlo agire: scoperto da tests/duel_test.gd).
	var armored: bool = not heavy and bool(_cfg.get("armor", false)) and (state == State.WINDUP or state == State.ATTACK)
	if not armored:
		var away := global_position - from_pos
		away.y = 0.0
		if away.length_squared() < 0.001:
			away = Vector3.BACK
		velocity = away.normalized() * float(_cfg["knockback"])
	# Scintille azzurre invece che arancioni quando la corazza regge: si capisce che il colpo non lo ha interrotto.
	Fx.burst(global_position + Vector3(0, 0.7, 0), Color(0.7, 0.88, 1.0) if armored else Color(1.0, 0.75, 0.4), 12)
	Fx.add_trauma(0.12 if armored else 0.22)
	if hp <= 0 and kind == "drowned" and not _rose and not heavy:   # si rialza una volta
		_rose = true
		hp = maxi(1, max_hp / 2)
		stun(1.5)
		Audio.play(&"enemy_windup", global_position, 0.0, 0.4)
		Fx.burst(global_position + Vector3(0, 0.6, 0), Color(0.4, 0.8, 0.85), 24, 1.2)
		return
	if hp <= 0:
		_die()
		return
	Audio.play(&"enemy_hurt", global_position, 0.0, 0.8 if kind == "brute" else 1.0)
	if heavy:
		stun(0.7 if kind in BOSSES else 1.0)
	elif not armored:
		var left := _stun - _t if state == State.STAGGER else 0.0   # colpire uno stordito non lo sveglia prima
		_enter(State.STAGGER)
		_stun = maxf(0.0, left)


func _die() -> void:
	alive = false
	if fooled():
		set_meta("fooled", true)
	_queue.clear()
	state = State.DEAD
	Audio.play(&"enemy_die", global_position, 0.0, 0.8 if kind == "brute" else 1.0)
	Audio.play(&"page_close", global_position, 0.0, 0.7)
	Fx.burst(global_position + Vector3(0, 0.6, 0), Color(0.95, 0.9, 0.8), 26, 1.3)
	Fx.add_trauma(0.35)
	_warn.visible = false
	_col.set_deferred("disabled", true)
	var tw := create_tween()
	# Si accartoccia: prima da una parte, poi dall'altra, poi e' una pallina.
	var ball := clampf((_col.shape as CapsuleShape3D).radius * 0.75, 0.22, 0.6) if _col.shape is CapsuleShape3D else 0.34
	var away := (global_position - target.global_position) if is_instance_valid(target) else Vector3.ZERO
	away.y = 0.0
	away = away.normalized()
	tw.tween_property(_visual, "scale", Vector3(0.5, 0.75, 1.15), 0.07)
	tw.tween_property(_visual, "scale", Vector3(0.75, 0.4, 0.45), 0.07)
	tw.tween_property(_visual, "scale", Vector3(0.35, 0.35, 0.35), 0.06)
	tw.tween_callback(func() -> void:
		_visual.visible = false
		if not alive:
			Fx.wad(global_position, _body_color, ball, away))
	defeated.emit()


## Agguato: aspetta a terra, piegato come un foglio, finche' il robot non e' vicino (o non lo calpesta con la spada).
func fold() -> void:
	folded = true
	state = State.IDLE
	_warn.visible = false
	_visual.scale = Vector3(1.3, 0.04, 1.3)


func unfold() -> void:
	if not folded or not alive:
		return
	folded = false
	Audio.play(&"page_open", global_position, 3.0, 0.7)
	Fx.burst(global_position + Vector3(0, 0.3, 0), Color(0.95, 0.92, 0.82), 22, 1.1)
	stun(0.6)   # il tempo di accorgersene
	_visual.scale = Vector3(1.3, 0.04, 1.3)
	create_tween().tween_property(_visual, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wait := 0.12
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if n != self and str(n.get("ambush")) == ambush and bool(n.get("folded")):
			get_tree().create_timer(wait).timeout.connect(Callable(n, "unfold"))
			wait += 0.12


func reset() -> void:
	## Chiamato dal santuario: il nemico torna com'era all'inizio (con i punti vita della difficolta' attuale).
	max_hp = Settings.enemy_hp(int(_cfg["hp"]))
	hp = max_hp
	alive = true
	state = State.IDLE
	_t = 0.0
	enraged = false
	_pattern = "lunge"
	_seen = false
	_unseen = 0.0
	_look_t = 0.0
	_queue.clear()
	_rose = false
	_dodge_t = 0.0
	_dodge_cd = 0.0
	_stun = 0.0
	_exposed = false
	_attacks = 0
	_blink_cd = 0.0
	if _robot != null:
		target = _robot
	_cfg = KINDS.get(kind, KINDS["guardian"])
	_eye_mat.albedo_color = Color(1.0, 0.65, 0.15) if kind == "warden" else Color(1.0, 0.25, 0.2)
	_eye_mat.emission = _eye_mat.albedo_color
	_warn.scale = Vector3.ONE
	velocity = Vector3.ZERO
	global_position = spawn_position
	_visual.rotation = Vector3(0, deg_to_rad(spawn_yaw), 0)
	_visual.scale = Vector3.ONE
	_visual.visible = true
	folded = false
	if ambush != "":
		fold()
	_warn.visible = false
	_eye_mat.emission_energy_multiplier = 2.0
	_col.set_deferred("disabled", false)
	reset_physics_interpolation()


func _flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_body_mat.albedo_color = Color(1.0, 0.9, 0.9)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body_mat, "albedo_color", _body_color, 0.25)


func _add_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = VIS_RANGE   # oltre la portata della camera: niente draw call, ne' ombra
	if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(mi)
	return mi
