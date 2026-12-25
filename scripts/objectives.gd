extends RefCounted
## "Prossimo passo": un promemoria nel menu di pausa per chi ha lasciato il gioco per qualche giorno.
## Segue il percorso principale (lanterna, ingranaggio, Custode, brace, nucleo) e poi i segreti rimasti.
## Non dice come fare, solo dove guardare: niente spoiler degli enigmi.

const SEALS := [["s_water", "le Chiuse (ovest)"], ["s_light", "i Lanternai (est)"], ["s_bells", "le Campane (sud-ovest)"], ["s_works", "i Calchi (sud-est)"]]


const NAMES := [["n_wood", "il Bosco (nord-ovest del Porto)"], ["n_wind", "il Crinale del Vento (nord-est)"], ["n_salt", "le Saline (sud-ovest)"], ["n_wreck", "i Relitti (sud-est)"]]


## `keys`: chiavi possedute; `chests`/`notes`: (trovati, totali); `done`: il finale e' gia' stato raggiunto.
static func next_step(keys: Array, chests: Vector2i, notes: Vector2i, done: bool) -> String:
	if not keys.has("lantern"):
		return "Sull'altopiano, a nord del cortile, c'è una lanterna: senza, i sentieri nascosti non si vedono."
	if not keys.has("cog"):
		return "In fondo al corridoio c'è un ingranaggio. Una porta di pietra ne ha l'incavo."
	if not keys.has("warden"):
		return "L'Archivio custodisce qualcosa: sconfiggi il Custode."
	if not keys.has("ember"):
		return "La Fucina si apre a est dell'Archivio. Una brace ancora accesa serve al sigillo della rampa."
	if not keys.has("core"):
		return "Il nucleo ti aspetta in cima alla rampa del sacrario."
	if not done and keys.has("atlas"):
		if keys.has("blank"):
			return "Oltre il ponte, sull'ultima isola, c'è un tavolo. È la fine del viaggio."
		if keys.has("st4"):
			return "Il Bianco è davanti a te, a sud dell'Ultimo Scoglio."
		if keys.has("names"):
			return "I quattro nomi hanno aperto un ponte a sud del Porto: porta all'Ultimo Scoglio."
		var lands: Array[String] = []
		for n: Array in NAMES:
			if not keys.has(n[0]):
				lands.append(n[1])
		if lands.size() == NAMES.size():
			return "La pagina bianca, nella torre, porta all'Arcipelago: il mondo che il Primo aveva copiato. Servono i nomi delle sue quattro terre."
		return "Mancano i nomi di queste terre: %s." % ", ".join(lands)
	if not done:
		if keys.has("double"):
			return "La porta in fondo alla torre è aperta. Dentro c'è l'Atlante, e forse non è l'ultima pagina."
		if keys.has("tower"):
			return "I quattro sigilli sono al loro posto: la torre a nord della piazza è aperta." + ("" if keys.has("quill") else "\n(Oltre i Calchi, il Margine: non è obbligatorio.)")
		var left: Array[String] = []
		for s: Array in SEALS:
			if not keys.has(s[0]):
				left.append(s[1])
		if left.size() == SEALS.size():
			return "La porta a sud del cortile si è aperta sulla Città Copiata. Servono i sigilli dei suoi quattro quartieri."
		return "Mancano sigilli in questi quartieri: %s." % ", ".join(left)
	# Dopo il finale: segreti rimasti, dal piu' lontano dal percorso principale ai conteggi.
	if not keys.has("sigil"):
		return "Un sigillo è rimasto da qualche parte nell'Archivio: un cancello del cortile ne porta il segno."
	if not keys.has("glyphs"):
		return "La stele del cortile mostra tre segni. Da qualche parte stanno le placche."
	if not keys.has("lens"):
		return "A est del cortile, oltre una porta di brace, cresce un giardino."
	if not keys.has("bombs"):
		return "Nella Fucina, vicino al santuario, è rimasto qualcosa di rumoroso."
	if not keys.has("hook"):
		return "Nel corridoio oltre l'altopiano un muro è crepato. Dietro si sente un'eco."
	if not keys.has("beam"):
		return "Nelle Gallerie, oltre la voragine, un cristallo spento aspetta la luce."
	var missing_c := chests.y - chests.x
	var missing_n := notes.y - notes.x
	if missing_c > 0 or missing_n > 0:
		return "Mancano %d forzieri e %d pagine. La mappa mostra dove non sei ancora stato." % [missing_c, missing_n]
	return "Hai trovato tutto. Il Cartografo può riposare."
