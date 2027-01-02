// Voitures de la ville (MultiMesh) : la peinture prend la couleur de l'instance (INSTANCE_CUSTOM.rgb), les autres parties
// gardent la couleur du sommet ; le rôle est dans l'alpha du sommet (1 peinture, 0,75 vitre, 0,5 feu arrière, 0,25 phare ;
// 0,44 et 0,19 : les mêmes sur un vrai modèle, où ils sont des filets plus fins, donc plus vifs pour se voir autant).
// 0,33 et 0,12 : le reste du bloc optique d'un vrai modèle, éclairé la nuit seulement. Forces : CarrosseriesVille.ECLATS.
// INSTANCE_CUSTOM.a > 0,5 : la voiture freine (feux arrière vifs). `nuit` allume phares et feux.
shader_type spatial;

// INSTANCE_CUSTOM.a < 0 : autobus à l'arrêt, freins serrés, portes ouvertes de −a (0 à 1). Rôles 0,80 et 0,86 : ses vantaux (cadre, vitre).
uniform float nuit = 0.0;
const vec2 PORTES[2] = {vec2(4.75, 0.55), vec2(0.15, 0.65)};      // milieu, demi-largeur : CorpsBus.PORTES
const float FLANC = 1.275;                                        // CorpsBus.W / 2

varying vec3 v_couleur;
varying float v_role;
varying float v_frein;

void vertex() {
	v_role = COLOR.a;
	v_couleur = v_role > 0.9 ? INSTANCE_CUSTOM.rgb : COLOR.rgb;
	v_frein = INSTANCE_CUSTOM.a < 0.0 ? 1.0 : INSTANCE_CUSTOM.a;
	if (INSTANCE_CUSTOM.a < 0.0 && v_role > 0.78 && v_role < 0.89) {
		// chaque vantail pivote vers l'intérieur autour de son montant
		vec2 porte = VERTEX.z > 2.5 ? PORTES[0] : PORTES[1];
		float cote = sign(VERTEX.z - porte.x);
		float montant = porte.x + cote * porte.y;
		float a = -INSTANCE_CUSTOM.a * 1.5 * cote;
		mat2 tourne = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));      // (x, z)
		VERTEX.xz = tourne * (VERTEX.xz - vec2(-FLANC, montant)) + vec2(-FLANC, montant);
		NORMAL.xz = tourne * NORMAL.xz;
	}
	// > 1,5 : le vrai modèle est dessiné à sa place ; la caisse ne fait plus que l'ombre, rentrée sous la tôle
	if (INSTANCE_CUSTOM.a > 1.5) {
		VERTEX *= IN_SHADOW_PASS ? 0.94 : 0.0;
	}
}

void fragment() {
	ALBEDO = v_couleur;
	if (v_role > 0.9) {
		ROUGHNESS = 0.32;
		METALLIC = 0.35;
		SPECULAR = 0.6;
	} else if (v_role > 0.6 && v_role < 0.66) {      // 0,64 : intérieur d'un bus, éclairé la nuit
		ROUGHNESS = 0.7;
		EMISSION = v_couleur * vec3(1.0, 0.88, 0.68) * 0.75 * nuit;
	} else if (v_role > 0.78 && v_role < 0.83) {      // 0,80 : cadre d'un vantail
		ROUGHNESS = 0.5;
	} else if (v_role > 0.66 && v_role < 0.72 || v_role > 0.83 && v_role < 0.89) {      // 0,69 : ses vitres, de loin
		ROUGHNESS = 0.08;
		METALLIC = 0.4;
		SPECULAR = 0.8;
		EMISSION = vec3(1.0, 0.86, 0.62) * 0.42 * nuit;
	} else if (v_role > 0.6) {
		ROUGHNESS = 0.08;
		METALLIC = 0.4;
		SPECULAR = 0.8;
	} else if (v_role > 0.4) {
		ROUGHNESS = 0.3;
		EMISSION = v_role < 0.47
			? vec3(1.0, 0.012, 0.008) * (v_frein > 0.5 ? 4.5 : 0.4 + 2.2 * nuit)
			: vec3(1.0, 0.06, 0.04) * (v_frein > 0.5 ? 3.0 : 0.25 + 1.2 * nuit);
	} else if (v_role > 0.29) {      // bloc arrière d'un vrai modèle : sombre le jour ; le freinage s'y voit moins le jour que sur les feux
		ROUGHNESS = 0.7;
		EMISSION = vec3(1.0, 0.03, 0.02) * (v_frein > 0.5 ? mix(0.0, 3.0, nuit) : 1.45 * nuit);
	} else if (v_role > 0.15) {
		ROUGHNESS = 0.2;
		EMISSION = vec3(1.0, 0.95, 0.82) * (0.1 + 3.0 * nuit * (v_role < 0.22 ? 2.6 : 1.0));
	} else if (v_role > 0.08) {      // bloc avant d'un vrai modèle
		ROUGHNESS = 0.7;
		EMISSION = vec3(1.0, 0.95, 0.82) * 3.0 * nuit;
	} else {
		ROUGHNESS = 0.7;
	}
}
