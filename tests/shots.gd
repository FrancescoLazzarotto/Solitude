extends SceneTree
## Strumento (non un test): scatta schermate dei punti chiave per giudicare a occhio il livello.
## Va lanciato CON finestra (non --headless): godot --path . --script tests/shots.gd -- --carto-test --out=<cartella>

func _initialize() -> void:
	var out := "."
	var only: PackedStringArray = []   # --only=09,16
	var from := ""   # --from=35 : solo gli scatti da quel numero in poi
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--from="):
			from = a.substr(7)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(10):
		await process_frame
	var p: CharacterBody3D = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var spots := [
		["01_cortile", Vector3(0, 0.05, 6.5), []],
		["02_altopiano", Vector3(0, 2.05, -10.0), ["lantern"]],
		["03_corridoio_porta", Vector3(8, 0.05, -17.0), ["lantern", "lever"]],
		["04_sala_ingresso", Vector3(5.5, 0.05, -23.5), ["lantern", "lever", "cog"]],
		["05_arena_boss", Vector3(2, 0.05, -29.0), ["lantern", "lever", "cog"]],
		["06_rampa_sacrario", Vector3(2, 0.05, -35.0), ["lantern", "lever", "cog"]],
		["07_pedana_nucleo", Vector3(2, 2.05, -41.0), ["lantern", "lever", "cog", "warden"]],
		["08_cancello_cisterna", Vector3(-7.0, 0.05, 4.0), ["lantern"]],
		["09_cisterna_ingresso", Vector3(-14.5, 0.05, 4.0), ["sigil"]],
		["10_cisterna_dais", Vector3(-21.0, 0.05, 0.0), ["sigil"]],
		["11_sigillo_sala", Vector3(-2.5, 0.05, -38.0), ["lantern", "lever", "cog"]],
		["12_placca_anello", Vector3(6.5, 0.05, 4.5), []],
		["13_portale_sud", Vector3(0.0, 0.05, 8.2), []],
		["14_camera_segni", Vector3(0.0, 0.05, 15.0), ["glyphs"]],
		["15_fonderia_ingresso", Vector3(13.0, 0.05, -31.5), ["lantern", "lever", "cog"]],
		["16_fonderia_stanza", Vector3(19.0, 0.05, -33.0), ["lantern", "lever", "cog"]],
		["17_fonderia_fossato", Vector3(23.0, 0.05, -36.5), ["lantern", "lever", "cog", "forge"]],
		["18_fonderia_brace", Vector3(25.0, 0.05, -42.0), ["lantern", "lever", "cog", "forge"]],
		["19_sigillo_rampa", Vector3(2.0, 0.05, -33.0), ["lantern", "lever", "cog"]],
		["20_cancello_serra", Vector3(7.0, 0.05, 4.0), []],
		["21_serra_ingresso", Vector3(13.0, 0.05, 4.0), ["ember"]],
		["22_serra_pedana", Vector3(22.0, 0.05, 6.0), ["ember"]],
		["23_cancello_osservatorio", Vector3(-18.0, 0.05, -5.0), ["sigil"]],
		["24_osservatorio_ingresso", Vector3(-18.0, 0.05, -16.5), ["sigil", "lens"]],
		["26_muro_crepato", Vector3(8.4, 0.05, -11.7), ["lever"]],
		["27_gallerie_ingresso", Vector3(12.5, 0.05, -11.5), ["bombs"]],
		["28_voragine", Vector3(15.3, 0.05, -18.0), ["hook"]],
		["29_specchi", Vector3(25.0, 0.05, -17.5), []],
		["30_vena", Vector3(26.0, 0.05, -9.5), ["beam"]],
		["31_bussola", Vector3(2.6, 0.05, 8.6), []],
		["32_scorta", Vector3(8.4, 0.05, 9.2), []],
		["33_eco", Vector3(-0.2, 0.05, -23.6), []],
		["34_talpa", Vector3(12.4, 0.05, -20.8), []],
		["35_porta_citta", Vector3(-8.4, 0.05, 8.4), ["core"]],
		["36_ingresso", Vector3(-7.0, 0.05, 33.0), []],
		["37_piazza", Vector3(-3.0, 0.05, 44.0), ["s_water", "s_light"]],
		["38_chiuse_a2", Vector3(-17.0, 0.05, 45.0), ["w1"]],
		["39_chiuse_a1", Vector3(-17.0, 0.05, 32.0), []],
		["40_lanternai_d1", Vector3(20.5, 0.05, 32.0), []],
		["41_lanternai_d2", Vector3(21.0, 0.05, 43.5), []],
		["42_lanternai_d3", Vector3(20.5, 0.05, 57.0), ["light"]],
		["43_campane_b3", Vector3(-7.0, 0.05, 56.0), []],
		["44_campane_a4", Vector3(-22.0, 0.05, 67.0), []],
		["45_calchi_c3", Vector3(7.0, 0.05, 55.0), []],
		["46_colata", Vector3(7.0, 0.05, 63.2), ["arena1"]],
		["47_calchi_d4", Vector3(21.0, 0.05, 68.0), []],
		["48_torre", Vector3(7.0, 0.05, 35.0), ["s_bells", "s_works"]],
		["49_atlante", Vector3(8.0, 0.05, 28.3), ["double"]],
		["50_margine", Vector3(7.0, 0.05, 80.0), []],
		["51_margine_ovest", Vector3(-8.0, 0.05, 84.0), ["st1"]],
		["52_margine_disegno", Vector3(-22.0, 0.05, 86.0), ["st2"]],
		["53_margine_macchie", Vector3(21.0, 0.05, 82.0), []],
		["54_gomma", Vector3(3.0, 0.05, 105.0), ["st3", "arena3"]],
		["55_penna", Vector3(3.0, 0.05, 114.5), ["eraser"]],
		["56_molo", Vector3(0, 0.05, 153.5), ["atlas"]],
		["57_porto", Vector3(0, 0.05, 171.5), []],
		["58_porto_sud", Vector3(2, 0.05, 178), []],
		["59_bosco1", Vector3(-20, 0.05, 175), []],
		["60_bosco2", Vector3(-20.5, 0.05, 159), ["wd1"]],
		["61_cervo", Vector3(-20, 0.05, 147.5), ["wdx"]],
		["62_lanterne", Vector3(20, 0.05, 174), []],
		["63_crinale", Vector3(16.1, 0.05, 157), ["vt1"]],
		["64_crinale2", Vector3(20, 0.05, 150), []],
		["65_banderuola", Vector3(20.5, 0.05, 141), ["vt2"]],
		["66_saline", Vector3(-18, 0.05, 191), []],
		["67_sale", Vector3(-21, 0.05, 196.5), []],
		["68_saline2", Vector3(-20, 0.05, 211), ["sl1"]],
		["69_regina", Vector3(-20, 0.05, 228), ["sl_a", "sl2"]],
		["90_ingresso_forziere", Vector3(-6.8, 0.05, 35.6), []],
		["91_belvedere", Vector3(10.6, 1.3, 47.0), []],
		["92_prima_leva", Vector3(-16.4, 0.05, 32.0), []],
		["93_fiaschetta", Vector3(-16.2, 0.05, 56.2), []],
		["94_forno", Vector3(-6.4, 0.05, 59.0), []],
		["95_dietro_il_forno", Vector3(-1.9, 0.05, 57.4), []],
		["96_scriba", Vector3(-22.4, 0.05, 65.6), []],
		["97_finestra", Vector3(25.0, 0.05, 55.0), []],
		["80_terrazza_porto", Vector3(-4.2, 0.05, 173.2), []],
		["81_terrazza_bosco", Vector3(-18.0, 0.05, 178.6), []],
		["82_dietro_il_colle", Vector3(-24.5, 0.05, 161.9), []],
		["83_mulino", Vector3(21.0, 0.05, 178.0), []],
		["84_crinale", Vector3(19.2, 1.25, 162.0), []],
		["85_saline_torretta", Vector3(-20.0, 0.05, 189.0), []],
		["86_nascosto", Vector3(-25.5, 0.05, 185.8), []],
		["87_relitto", Vector3(24.0, 0.05, 207.0), []],
		["88_tavolo", Vector3(0.0, 0.05, 221.0), []],
		["70_relitti", Vector3(15, 0.05, 189), []],
		["71_relitti2", Vector3(20, 0.05, 206), ["wr1"]],
		["72_capitano", Vector3(20, 0.05, 221), ["wr2"]],
		["73_scoglio", Vector3(0, 0.05, 190), ["names"]],
		["74_bianco", Vector3(0, 0.05, 206), ["st4"]],
		["75_tavolo", Vector3(0, 0.05, 224.5), ["blank"]],
		["25_osservatorio_pedana", Vector3(-18.0, 0.05, -19.5), ["sigil", "lens"]],
	]
	for s: Array in spots:
		for k: String in s[2]:
			main.grant_key(k, true)
		if s[0].begins_with("27"):
			main.break_wall("gallery", true)
		p.teleport_to(s[1])
		main._snap_camera()
		for e in main.enemies:   # con la fisica spenta il culling per distanza non si aggiorna da solo
			e._model.visible = e.global_position.distance_to(s[1]) < e.CULL_DIST
		if s[0] < from or (not only.is_empty() and s[0].substr(0, 2) not in only):
			continue
		for i in range(25):
			await process_frame
		RenderingServer.force_draw()   # anche se la finestra e' coperta o ridotta a icona
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [out, s[0]])
		print("scatto ", s[0])
	quit(0)
