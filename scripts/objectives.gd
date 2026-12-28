extends RefCounted
## "Prossimo passo": un promemoria nel menu di pausa per chi ha lasciato il gioco per qualche giorno.
## Segue il percorso principale (lanterna, ingranaggio, Custode, brace, nucleo) e poi i segreti rimasti.
## Non dice come fare, solo dove guardare: niente spoiler degli enigmi.

const Lang := preload("res://scripts/lang.gd")
const Paths := preload("res://scripts/paths.gd")
const SEALS := [["s_water", "le Chiuse (ovest)"], ["s_light", "i Lanternai (est)"], ["s_bells", "le Campane (sud-ovest)"], ["s_works", "i Calchi (sud-est)"]]


const NAMES := [["n_wood", "il Bosco (nord-ovest del Porto)"], ["n_wind", "il Crinale del Vento (nord-est)"], ["n_salt", "le Saline (sud-ovest)"], ["n_wreck", "i Relitti (sud-est)"]]


## `keys`: chiavi possedute; `chests`/`notes`: (trovati, totali); `done`: il finale e' gia' stato raggiunto.
static func next_step(keys: Array, chests: Vector2i, notes: Vector2i, done: bool) -> String:
	if not keys.has("lantern"):
		return Lang.t("Sull'altopiano, a nord del cortile, c'è una lanterna: senza, i sentieri nascosti non si vedono.")
	if not keys.has("cog"):
		return Lang.t("In fondo al corridoio c'è un ingranaggio. Una porta di pietra ne ha l'incavo.")
	if not keys.has("warden"):
		return Lang.t("L'Archivio custodisce qualcosa: sconfiggi il Custode.")
	if not keys.has("ember"):
		return Lang.t("La Fucina si apre a est dell'Archivio. Una brace ancora accesa serve al sigillo della rampa.")
	if not keys.has("core"):
		return Lang.t("Il nucleo ti aspetta in cima alla rampa del sacrario.")
	if Paths.is_demo():
		return Lang.t("La porta a sud del cortile ha la forma del nucleo che porti.")
	if not done and keys.has("atlas"):
		if keys.has("blank"):
			return Lang.t("Oltre il ponte, sull'ultima isola, c'è un tavolo. È la fine del viaggio.")
		if keys.has("st4"):
			return Lang.t("Il Bianco è davanti a te, a sud dell'Ultimo Scoglio.")
		if keys.has("names"):
			return Lang.t("I quattro nomi hanno aperto un ponte a sud del Porto: porta all'Ultimo Scoglio.")
		var lands: Array[String] = []
		for n: Array in NAMES:
			if not keys.has(n[0]):
				lands.append(Lang.t(n[1]))
		if lands.size() == NAMES.size():
			return Lang.t("La pagina bianca, nella torre, porta all'Arcipelago: il mondo che il Primo aveva copiato. Servono i nomi delle sue quattro terre.")
		return Lang.t("Mancano i nomi di queste terre: %s.") % ", ".join(lands)
	if not done:
		if keys.has("double"):
			return Lang.t("La porta in fondo alla torre è aperta. Dentro c'è l'Atlante, e forse non è l'ultima pagina.")
		if keys.has("tower"):
			return Lang.t("I quattro sigilli sono al loro posto: la torre a nord della piazza è aperta.") + ("" if keys.has("quill") else Lang.t("\n(Oltre i Calchi, il Margine: non è obbligatorio.)"))
		var left: Array[String] = []
		for s: Array in SEALS:
			if not keys.has(s[0]):
				left.append(Lang.t(s[1]))
		if left.size() == SEALS.size():
			return Lang.t("La porta a sud del cortile si è aperta sulla Città Copiata. Servono i sigilli dei suoi quattro quartieri.")
		return Lang.t("Mancano sigilli in questi quartieri: %s.") % ", ".join(left)
	# Dopo il finale: segreti rimasti, dal piu' lontano dal percorso principale ai conteggi.
	if not keys.has("sigil"):
		return Lang.t("Un sigillo è rimasto da qualche parte nell'Archivio: un cancello del cortile ne porta il segno.")
	if not keys.has("glyphs"):
		return Lang.t("La stele del cortile mostra tre segni. Le stesse forme sono incise su tre placche, in tre stanze diverse.")
	if not keys.has("lens"):
		return Lang.t("A est del cortile, oltre una porta di brace, cresce un giardino.")
	if not keys.has("bombs"):
		return Lang.t("Nella Fucina, vicino al santuario, è rimasto qualcosa di rumoroso.")
	if not keys.has("hook"):
		return Lang.t("Nel corridoio oltre l'altopiano un muro è crepato. Dietro si sente un'eco.")
	if not keys.has("beam"):
		return Lang.t("Nelle Gallerie, oltre la voragine, un cristallo spento aspetta la luce.")
	if not keys.has("decoy"):
		return Lang.t("Nella prima stanza della Città Copiata, appena oltre il corridoio, c'è un forziere di carta.")
	var missing_c := chests.y - chests.x
	var missing_n := notes.y - notes.x
	if missing_c > 0 or missing_n > 0:
		return Lang.t("Mancano %d forzieri e %d pagine. La mappa mostra dove non sei ancora stato.") % [missing_c, missing_n]
	return Lang.t("Hai trovato tutto. Il Cartografo può riposare.")
