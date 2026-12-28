extends RefCounted
## Lingua del gioco. Il testo di partenza e' l'italiano, scritto dove serve; levels/en.json lo traduce
## ({testo italiano: testo inglese}). Le etichette con un testo intero si traducono da sole (Godot lo fa per i Control);
## chi compone una frase ("%s", pezzi sommati) o la disegna a mano passa da `t`.
## Per aggiungere una lingua: un altro file accanto a en.json, una voce in LANGS e una in NAMES.

const LANGS := ["auto", "it", "en", "es", "fr", "de"]
const NAMES := {"auto": "Automatica (sistema)", "it": "Italiano", "en": "English", "es": "Español", "fr": "Français", "de": "Deutsch"}
const FILE := "res://levels/%s.json"
## Inizi di frase che il gioco completa con un nome: si traducono i due pezzi.
## Articoli che in mezzo alla frase vanno in minuscolo (francese e tedesco mettono i due punti: resta tutto com'e').
const ARTICLES := {"en": ["The ", "A "], "es": ["El ", "La ", "Un ", "Una "]}
const PREFIXES := ["Parla con ", "Raccogli ", "Suona "]

static var _loaded: Dictionary = {}


static func t(text: String) -> String:
	return str(TranslationServer.translate(text)) if text != "" else ""


## Un nome in mezzo alla frase: in inglese l'articolo iniziale diventa minuscolo ("Talk to the First").
static func inner(text: String) -> String:
	var s := t(text)
	for a: String in ARTICLES.get(TranslationServer.get_locale().left(2), []):
		if s.begins_with(a):
			return s[0].to_lower() + s.substr(1)
	return s


## Il testo di un'azione ("Apri il forziere", oppure "Parla con " + nome).
static func prompt(text: String) -> String:
	var whole := t(text)
	if whole != text:
		return whole
	for p: String in PREFIXES:
		if text.begins_with(p):
			return t(p) + inner(text.substr(p.length()))
	return text


## La lingua da usare per una scelta nelle opzioni ("auto" = quella del sistema, inglese se non c'e').
static func resolve(choice: String, is_test := false) -> String:
	if choice != "auto" and choice in LANGS:
		return choice
	var system := OS.get_locale_language()
	return "it" if is_test else system if system in LANGS else "en"


static func use(lang: String) -> void:
	if lang != "it" and not _loaded.has(lang):
		var tr_res := Translation.new()
		tr_res.locale = lang
		var d := table(lang)
		for k: String in d:
			tr_res.add_message(k, str(d[k]))
		TranslationServer.add_translation(tr_res)
		_loaded[lang] = true
	if TranslationServer.get_locale() != lang:
		TranslationServer.set_locale(lang)


static func table(lang: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FILE % lang)) != OK or not (json.data is Dictionary):
		push_warning("Traduzione illeggibile: %s" % lang)
		return {}
	return json.data
