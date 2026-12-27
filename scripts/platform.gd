extends RefCounted
## Ponte verso il negozio. Con l'estensione GodotSteam presente (singleton "Steam") gli obiettivi arrivano anche li',
## con gli stessi id di profile.gd; senza, non succede niente. Il resto del gioco parla solo con questo file.

static func unlock(id: String) -> void:
	if not Engine.has_singleton("Steam"):
		return
	var steam := Engine.get_singleton("Steam")
	steam.call("setAchievement", id)
	steam.call("storeStats")
