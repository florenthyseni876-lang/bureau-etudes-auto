extends SuiteTests
## Lot 10 — Personnalisation (scripts/tuning/) : règles identiques à la version web (js/58), rendu sur la voiture, achats,
## conduite, conformité lue par la police. Références : outils/tuning_web.js → tuning_references.json.

func tests() -> Array:
	return [
		["Règles : bilans, prix et banc identiques à la version web", _test_regles],
	]


func _references() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/tuning_references.json"))


## 14 modèles × 7 configurations : puissance, masse, performances, fiabilité, infractions, banc ; prix et pose de chaque pièce.
func _test_regles() -> Array:
	var ref := _references()
	var ecarts: Array[String] = []
	var pire := 0.0
	for b: Dictionary in ref.bilans:
		var cfg := ReglesTuning.nettoyer(ref.configs[int(b.i)])
		var st := ReglesTuning.bilan(b.m, cfg)
		var bc := ReglesTuning.courbes(b.m, cfg)
		var nous := {"ch": st.ch, "nm": st.nm, "mass": st.mass, "grip": st.grip, "brake": st.brake, "turn": st.turn, "rel": st.rel, "db": st.db,
			"gc": st.gc, "over": st.over, "acc": st.drv.acc}
		for k: String in nous:
			if absf(float(nous[k]) - float(b[k])) > 0.0101:
				ecarts.append("%s#%d %s %s ≠ %s" % [b.m, b.i, k, nous[k], b[k]])
		for k: String in ["t100", "t100s", "vmax", "vmax0"]:
			var e := absf(float(st[k]) - float(b[k])) / maxf(0.1, float(b[k]))
			pire = maxf(pire, e)
			if e > 0.01:
				ecarts.append("%s#%d %s %s ≠ %s" % [b.m, b.i, k, st[k], b[k]])
		var legal: Array = st.legal.map(func(x: Dictionary) -> String: return x.txt)
		if legal != b.legal:
			ecarts.append("%s#%d infractions %s ≠ %s" % [b.m, b.i, legal, b.legal])
		if [bc.pic_ch, bc.pic_ch_rpm, bc.pic_nm, bc.pic_nm_rpm] != b.banc.map(func(x: float) -> int: return int(x)):
			ecarts.append("%s#%d banc %s ≠ %s" % [b.m, b.i, [bc.pic_ch, bc.pic_ch_rpm, bc.pic_nm, bc.pic_nm_rpm], b.banc])
	var vide := ReglesTuning.config_vide()
	for p: Dictionary in ref.prix:
		for k in ref.pieces.size():
			var id: String = ref.pieces[k]
			if ReglesTuning.prix_piece(p.m, id) != float(p.pieces[k]):
				ecarts.append("%s prix %s" % [p.m, id])
			if ReglesTuning.compatible(p.m, vide, id).ok != (str(p.pose)[k] == "1"):
				ecarts.append("%s pose %s" % [p.m, id])
		if ReglesTuning.devis(p.m, vide, {"k": "paint", "f": "nacre", "c": 0x1f3a8a, "c2": 0x101114}).price != float(p.peinture):
			ecarts.append("%s peinture" % p.m)
		if ReglesTuning.devis(p.m, vide, {"k": "wrap", "t": "chrome", "c": 0}).price != float(p.film):
			ecarts.append("%s film" % p.m)
		for k in 4:
			var q := ReglesTuning.devis(p.m, vide, {"k": "wheels", "m": "grille", "i": 14 + 2 * k, "c": 0})
			if [q.price, float(q.niv), float(q.ok)] != p.jantes[k]:
				ecarts.append("%s jantes %d : %s ≠ %s" % [p.m, 14 + 2 * k, [q.price, q.niv, q.ok], p.jantes[k]])
	return [ecarts.is_empty(), "%d bilans, %d listes de prix ; pire écart de performance %.2f %% ; %d écart(s) : %s" % [ref.bilans.size(), ref.prix.size(), pire * 100.0, ecarts.size(), "aucun" if ecarts.is_empty() else ", ".join(ecarts.slice(0, 12))]]
