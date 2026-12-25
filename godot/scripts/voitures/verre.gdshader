// Vitres et glaces d'optiques : on voit au travers de face, elles reflètent le décor en biais (Fresnel).
shader_type spatial;

uniform vec4 teinte : source_color = vec4(0.012, 0.018, 0.02, 0.5);   // alpha : opacité de face
uniform float force : hint_range(0.0, 1.0) = 0.05;                      // reflet de face
#include "decor.gdshaderinc"
instance uniform float portee = 0.0;                                   // distance où la carrosserie passe au corps simple (0 : jamais)
uniform bool vitrage = true;                                           // faux : glace d'optique
global uniform float voitures_reflets;                                 // 0 en réglage bas : vitres sans reflet

varying vec3 v_monde;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	float f = mix(force, 0.85, pow(1.0 - nv, 5.0));
	float a = 1.0 - (1.0 - teinte.a) * (1.0 - f);
	ALBEDO = teinte.rgb;
	ROUGHNESS = 0.04;
	if (voitures_reflets > 0.5) {
		EMISSION = decor(r, v_monde, 0.0) * f / max(a, 0.01);   // le mélange le multipliera par l'opacité
	} else {
		ALBEDO = mix(teinte.rgb, vec3(0.25, 0.3, 0.34), f);       // un voile clair en biais, sans dessiner le décor
	}
	// derniers mètres avant le corps simple : la vitre en prend peu à peu la couleur et l'opacité (MateriauxVoiture.lointain)
	float t = vitrage && portee > 0.0 ? smoothstep(portee - min(5.0, portee * 0.3), portee - 0.4, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz)) : 0.0;
	ALBEDO = mix(ALBEDO, vec3(0.0331, 0.0395, 0.0467), t);
	EMISSION *= 1.0 - t;
	ROUGHNESS = mix(ROUGHNESS, 0.5, t);
	SPECULAR = mix(0.5, 0.12, min(1.0, t * 8.0));      // tout de suite : une vitre à demi mate prendrait un grand éclat de soleil
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0 - t);
	ALPHA = mix(a, 1.0, t);
}
