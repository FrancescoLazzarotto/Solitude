extends RefCounted
## "Prossimo passo": un promemoria nel menu di pausa per chi ha lasciato il gioco per qualche giorno.
## Segue il percorso principale (lanterna, ingranaggio, Custode, brace, nucleo) e poi i segreti rimasti.
## Non dice come fare, solo dove guardare: niente spoiler degli enigmi.

## `keys`: chiavi possedute; `chests`/`notes`: (trovati, totali); `done`: il finale e' gia' stato raggiunto.
static func next_step(keys: Array, chests: Vector2i, notes: Vector2i, done: bool) -> String:
	if not keys.has("lantern"):
		return "Cerca una lanterna nel cortile: al buio i sentieri nascosti non si vedono."
	if not keys.has("cog"):
		return "In fondo al corridoio c'è un ingranaggio. Una porta di pietra ne ha l'incavo."
	if not keys.has("warden"):
		return "L'Archivio custodisce qualcosa: sconfiggi il Custode."
	if not keys.has("ember"):
		return "La Fucina si apre a est dell'Archivio. Una brace ancora accesa serve al sigillo della rampa."
	if not done:
		return "Il nucleo ti aspetta in cima alla rampa del sacrario."
	# Dopo il finale: segreti rimasti, dal piu' lontano dal percorso principale ai conteggi.
	if not keys.has("sigil"):
		return "Un sigillo è rimasto da qualche parte nell'Archivio: un cancello del cortile ne porta il segno."
	if not keys.has("glyphs"):
		return "La stele del cortile mostra tre segni. Da qualche parte stanno le placche."
	if not keys.has("lens"):
		return "A est del cortile, oltre una porta di brace, cresce un giardino."
	var missing_c := chests.y - chests.x
	var missing_n := notes.y - notes.x
	if missing_c > 0 or missing_n > 0:
		return "Mancano %d forzieri e %d pagine. La mappa (M) mostra dove non sei ancora stato." % [missing_c, missing_n]
	return "Hai trovato tutto. Il Cartografo può riposare."
