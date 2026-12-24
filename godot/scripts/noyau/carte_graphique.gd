class_name CarteGraphique
extends RefCounted
## Qualité graphique conseillée d'après la carte du joueur : choisie au premier lancement, puis rappelée dans les réglages.
## Godot ne donne ni la mémoire vidéo ni la puissance : on lit le type de l'adaptateur et le nom du modèle. Une carte inconnue reçoit
## la valeur moyenne de son type, jamais « Ultra ».

const BASSE := 0
const MOYENNE := 1
const HAUTE := 2
const ULTRA := 3


## Carte de cette machine ("" sans affichage).
static func nom() -> String:
	return RenderingServer.get_video_adapter_name()


static func conseillee() -> int:
	if DisplayServer.get_name() == "headless":
		return HAUTE
	return qualite(nom(), RenderingServer.get_video_adapter_type(), DisplayServer.screen_get_size().y)


## Niveau pour ce modèle ; `hauteur` : celle de l'écran, un écran 4K demande quatre fois plus de travail qu'un 1080p.
static func qualite(modele: String, type: RenderingDevice.DeviceType, hauteur := 1080) -> int:
	var m := modele.to_lower()
	var q := _selon_modele(m, type)
	if hauteur > 1600 and q > BASSE and not _tres_puissante(m):
		q -= 1
	return q


static func _selon_modele(m: String, type: RenderingDevice.DeviceType) -> int:
	if type == RenderingDevice.DEVICE_TYPE_CPU or m.contains("llvmpipe") or m.contains("swiftshader") or m.contains("basic render"):
		return BASSE
	var n := _numero(m)
	if m.contains("rtx"):              # NVIDIA RTX : 2060 … 5090, ou carte de travail (« RTX A2000 »)
		if n < 2000 or m.contains("rtx a"):
			return HAUTE
		var rang := n % 100
		return ULTRA if rang >= 80 or (rang >= 70 and n >= 3000) or (rang >= 60 and n >= 4000) else (HAUTE if rang >= 60 else MOYENNE)
	if m.contains("gtx"):
		return HAUTE if n >= 1660 and n < 2000 or n in [1070, 1080, 980] else (MOYENNE if n >= 950 else BASSE)
	if m.contains("geforce"):          # GT 710, MX150, 940M
		return MOYENNE if m.contains("mx4") or m.contains("mx5") else BASSE
	if m.contains("radeon rx") or m.contains("radeon(tm) rx"):
		if n < 1000:                       # RX 460 … 590
			return MOYENNE
		var rang := n % 1000
		if n >= 9000:                      # RX 9060, 9070
			return ULTRA
		return ULTRA if rang >= 800 or (rang >= 700 and n >= 6000) else (HAUTE if rang >= 600 else MOYENNE)
	if m.contains("arc") and m.contains("intel") and type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return MOYENNE if m.contains("a3") else HAUTE
	if m.contains("apple m"):
		return HAUTE if m.contains("pro") or m.contains("max") or m.contains("ultra") else MOYENNE
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		# intégrées récentes : Radeon 680M à 890M, Vega des Ryzen, Van Gogh (Steam Deck), Iris Xe, Arc de portable
		for x: String in ["680m", "760m", "780m", "880m", "890m", "van gogh", "vangogh", "custom gpu 0405", "iris(r) xe", "iris xe", "arc"]:
			if m.contains(x):
				return MOYENNE
		return BASSE
	if type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return HAUTE
	return MOYENNE


static func _tres_puissante(m: String) -> bool:
	var n := _numero(m)
	return (m.contains("rtx") and n % 100 >= 80 and n >= 3000) or (m.contains("rtx") and n % 100 >= 70 and n >= 4000) or (m.contains("radeon rx") and n % 1000 >= 800 and n >= 6000)


## Premier nombre d'au moins trois chiffres du nom : « NVIDIA GeForce RTX 3060 Laptop GPU » → 3060.
static func _numero(m: String) -> int:
	var r := RegEx.create_from_string("\\d{3,5}").search(m)
	return int(r.get_string()) if r else 0


## Part de la définition de l'écran à calculer en 3D : l'interface reste toujours nette. En 4K, les deux premiers niveaux ne dépassent pas
## ce qu'une carte modeste sait faire.
static func echelle(q: int, hauteur: float) -> float:
	match q:
		BASSE:
			return clampf(900.0 / maxf(hauteur, 1.0), 0.4, 0.75)
		MOYENNE:
			return clampf(1200.0 / maxf(hauteur, 1.0), 0.5, 1.0)
	return 1.0
