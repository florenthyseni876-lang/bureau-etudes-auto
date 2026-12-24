// Passants (MultiMesh, un seul appel de dessin) : couleurs, options et animation de chaque piéton (MaillagePieton).
// Sommet : UV = (rôle de couleur + 0,4 × cuir chevelu, option + 0,4 × barbe), UV2 = (membre, part sous le genou ou le coude),
// CUSTOM0 = (ombre / 1,2 ; part du membre à sa racine). Rôles et options : MaillagePieton.Role et Option.
// Couleur d'instance (indices de palette) : r = peau + 8 × cheveux, g = haut + 16 × bas + 256 × barbe, b = chaussures + 8 × sac +
// 64 × casquette, a = carrure. INSTANCE_CUSTOM : x phase de la foulée (rad), y amplitude, z pose (1 = discute, 2 = assis, 3 = assis et parle),
// w = coiffure (7 : crâne rasé) + 8 × sac porté + 32 × manches longues + 64 × jupe + 128 × femme + 256 × veste + 512 × casquette. Toutes ces valeurs restent < 2 048 : exactes même
// quand le rendu Compatibilité les range sur 16 bits.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 palette[64];   // couleurs linéaires, à la suite : peaux, cheveux, casquettes, hauts, bas, chaussures, sacs
// première couleur de chaque liste (tailles des listes de Circulation : 7, 11, 5, 14, 9, 5, 5)
const int debut[6] = {0, 7, 18, 23, 37, 46};
const int debut_sacs = 51;

// CorpsPersonnage.REPOS
const vec3 HANCHE = vec3(0.092, 0.93, 0.0);
const float GENOU = 0.5;
const vec3 EPAULE = vec3(0.178, 1.412, -0.015);
const float COUDE = 1.135;

varying vec3 v_couleur;
varying float v_rugosite;
varying vec4 v_manche;      // couleur sous la manche courte ; hauteur au repos (0 : pas de coupe)

// rotation autour de l'axe x (angle > 0 : le bas du membre part vers l'arrière)
vec3 tourner(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z);
}

void vertex() {
	int role = int(UV.x + 0.5);
	int option = int(UV.y + 0.5);
	int membre = int(UV2.x + 0.5);
	int ic = int(COLOR.r + 0.5);
	int ih = int(COLOR.g + 0.5);
	int ib = int(COLOR.b + 0.5);
	int w = int(INSTANCE_CUSTOM.w + 0.5);
	int coiffure = w % 8;
	int sac = (w / 8) % 4;
	bool assis = INSTANCE_CUSTOM.z > 1.5;
	if (assis) {
		sac = 0;                 // le sac est posé, et la robe se plie mal : pantalon
	}
	bool manches = (w / 32) % 2 == 1;
	bool jupe = (w / 64) % 2 == 1 && !assis;
	bool femme = (w / 128) % 2 == 1;
	bool veste = (w / 256) % 2 == 1;
	bool casquette = (w / 512) % 2 == 1;

	vec3 peau = palette[debut[0] + ic % 8];
	vec3 bas = palette[debut[4] + (ih / 16) % 16];
	vec3 haut = palette[debut[3] + ih % 16];
	vec3 cheveux = palette[debut[1] + ic / 8];
	if (veste) haut = mix(haut, vec3(0.018, 0.018, 0.022), 0.6);
	v_rugosite = 0.88;
	if (role == 0) {
		v_couleur = mix(peau, cheveux * 0.6, fract(UV.y) * 2.5 * (ih >= 256 ? 0.8 : (femme ? 0.0 : 0.12)));
		v_couleur = mix(v_couleur, cheveux, fract(UV.x) * 2.25);
		v_couleur *= mix(vec3(0.62, 0.45, 0.4), vec3(1.0), min(1.0, CUSTOM0.r * 1.2));
		v_rugosite = 0.55;
	}
	else if (role == 1) { v_couleur = cheveux * 0.85; v_rugosite = 0.5; }
	else if (role == 2) v_couleur = palette[debut[2] + ib / 64];
	else if (role == 3) v_couleur = haut;
	else if (role == 4) v_couleur = jupe ? (membre > 0 ? peau : haut) : bas;
	else if (role == 5) { v_couleur = palette[debut[5] + ib % 8]; v_rugosite = 0.5; }
	else if (role == 6) { v_couleur = palette[debut_sacs + (ib / 8) % 8]; v_rugosite = 0.6; }
	else if (role == 7) v_couleur = haut;
	else if (role == 9) v_couleur = vec3(0.5, 0.48, 0.42);
	else if (role == 10) v_couleur = vec3(0.7, 0.71, 0.73);
	else if (role == 11) { v_couleur = vec3(0.75, 0.73, 0.7); v_rugosite = 0.2; }
	else if (role == 12) { v_couleur = mix(peau, vec3(0.48, 0.05, 0.05), femme ? 0.5 : 0.22) * 0.8; v_rugosite = 0.45; }
	else { v_couleur = vec3(0.012); v_rugosite = 0.15; }
	if (role > 0) v_couleur *= CUSTOM0.r * 1.2;

	v_manche = vec4(peau, role == 7 && !manches ? VERTEX.y : 9.0);

	bool montre = option == 0 || (option < 10 && !casquette && coiffure == option - 1) || (option == 10 && casquette)
		|| (option == 11 && sac == 1) || (option == 12 && sac == 2) || (option == 13 && jupe)
		|| option == 20 + (veste ? 1 : 0) + (femme ? 2 : 0);

	float ph = INSTANCE_CUSTOM.x;
	float amp = INSTANCE_CUSTOM.y;
	bool discute = INSTANCE_CUSTOM.z > 0.5 && INSTANCE_CUSTOM.z < 1.5;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (femme) {
		p.x *= 1.0 - 0.07 * (1.0 - smoothstep(1.55, 1.62, p.y)) * step(1.5, p.y);     // mâchoire
		if (membre > 2) {                            // épaules plus étroites, bras plus fins
			float axe = sign(p.x) * mix(0.178, 0.236, clamp((1.412 - p.y) / 0.52, 0.0, 1.0));
			p.x = axe + (p.x - axe) * 0.88 - sign(p.x) * 0.02;
			p.z = -0.015 + (p.z + 0.015) * 0.88;
		}
	}
	if (membre > 0) {
		float cote = (membre == 1 || membre == 3) ? -1.0 : 1.0;
		float avance = -cote * sin(ph) * amp;        // jambe gauche et bras droit ensemble
		float vers_avant = -cote * cos(ph);          // > 0 : la jambe revient vers l'avant, genou plié
		float a1;
		float a2;
		vec3 pivot;
		float joint;
		if (membre <= 2) {
			pivot = vec3(cote * HANCHE.x, HANCHE.yz);
			joint = GENOU;
			a1 = -avance;
			a2 = amp * (0.18 + 1.35 * max(0.0, vers_avant));
			if (assis) {
				a1 = -1.45;
				a2 = 1.4 + cote * 0.12;
			}
		} else {
			pivot = vec3(cote * EPAULE.x, EPAULE.yz);
			joint = COUDE;
			a1 = avance * 0.75;
			a2 = -(0.14 + amp * (0.55 + 0.5 * max(0.0, -avance / max(amp, 0.01))));
			if (sac == 2 && membre == 4) { a1 *= 0.35; a2 = -0.05; }
			if (discute) {
				a1 = membre == 4 ? -0.45 + 0.16 * sin(ph * 2.0) : -0.12;
				a2 = membre == 4 ? -1.25 + 0.35 * sin(ph * 3.0) : -0.55;
			}
			if (assis) {
				// mains sur les cuisses ; celui qui parle lève une main
				a1 = -0.42;
				a2 = -0.95;
				if (INSTANCE_CUSTOM.z > 2.5 && membre == 4) {
					a1 = -0.55 + 0.1 * sin(ph * 2.0);
					a2 = -1.5 + 0.35 * sin(ph * 3.0);
				}
			}
		}
		// bas du membre autour du genou ou du coude (pli adouci par UV2.y), puis tout le membre autour de sa racine
		vec3 g = vec3(pivot.x, joint, pivot.z);
		p = tourner(p - g, a2 * UV2.y) + g;
		n = tourner(n, a2 * UV2.y);
		// près de l'épaule et de la hanche, la peau suit à la fois le corps et le membre
		p = mix(p, tourner(p - pivot, a1) + pivot, CUSTOM0.g);
		n = normalize(mix(n, tourner(n, a1), CUSTOM0.g));
	} else if (option == 13) {
		// la jupe est poussée devant et derrière par les cuisses
		p.z += clamp(p.z / 0.08, -1.0, 1.0) * sin(abs(sin(ph)) * amp) * max(0.0, 0.93 - p.y) * 0.95;
	} else if (p.y > 0.95) {
		// buste légèrement penché en marchant, épaules à l'opposé des hanches
		float lacet = 0.16 * amp * sin(ph) * smoothstep(0.95, 1.4, p.y) * (1.0 - smoothstep(1.46, 1.54, p.y));
		p = vec3(p.x * cos(lacet) + p.z * sin(lacet), p.y, p.z * cos(lacet) - p.x * sin(lacet));
	}
	p.x *= mix(COLOR.a, 1.0, smoothstep(1.46, 1.52, p.y));
	// enfants : la tête est plus grande par rapport au corps
	float echelle = length(MODEL_MATRIX[1].xyz);
	float grosse = 1.0 + 0.45 * clamp((0.85 - echelle) / 0.25, 0.0, 1.0) * smoothstep(1.47, 1.53, p.y) * (membre == 0 ? 1.0 : 0.0);
	p = vec3(p.x * grosse, 1.5 + (p.y - 1.5) * grosse, p.z * grosse);
	VERTEX = montre ? p : vec3(0.0, 1.0, 0.0);
	NORMAL = n;
}

void fragment() {
	ALBEDO = v_manche.w < 1.2 ? v_manche.rgb * (v_manche.w > 1.185 ? 0.7 : 1.0) : v_couleur;
	ROUGHNESS = v_rugosite;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
