// Métal poli des voitures (chromes, cuvettes de phares, jantes, miroirs) : il reflète le décor dessiné de decor.gdshaderinc.
// La couleur par sommet, s'il y en a une, assombrit la matière (creux des jantes).
shader_type spatial;

uniform vec3 teinte : source_color = vec3(0.8);
uniform float voile : hint_range(0.0, 1.0) = 0.0;        // 0 : miroir, 1 : métal peint
uniform float reflet : hint_range(0.0, 1.0) = 0.8;      // part du décor reflétée de face
#include "decor.gdshaderinc"

varying vec3 v_monde;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz);
	vec3 base = teinte * COLOR.rgb;
	ALBEDO = base * (1.0 - reflet * 0.7);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.12, 0.6, voile);
	EMISSION = decor(r, v_monde, voile * 0.5) * mix(base, vec3(max(base.r, max(base.g, base.b))), pow(1.0 - nv, 5.0)) * reflet * 0.72;
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0);   // le décor remplace le ciel uni
}
