/*{
  "DESCRIPTION": "Lo que ve la cámara (la Brio o la del iPad), en vivo. Sirve para apuntarla y alinear la silueta con el escenario, o para proyectar solo a las personas.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Camera"],
  "INPUTS": [
    { "NAME": "camera", "TYPE": "image" },
    { "NAME": "cameraMask", "TYPE": "image" },
    { "NAME": "fuente", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Person", "Bright UV", "Dark Backlight"], "FLAGS": "generate_as_define", "LABEL": "Silhouette From" },
    { "NAME": "umbral", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.05, "MAX": 0.95, "LABEL": "Threshold" },
    { "NAME": "verSilueta", "TYPE": "bool", "DEFAULT": true, "LABEL": "Show Silhouette" },
    { "NAME": "soloPersonas", "TYPE": "bool", "DEFAULT": false, "LABEL": "Only People" },
    { "NAME": "brillo", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.0, "MAX": 2.0, "LABEL": "Brightness" },
    { "NAME": "zoom", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.3, "MAX": 3.0, "LABEL": "Camera Zoom" },
    { "NAME": "posicion", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.5, -0.5], "MAX": [0.5, 0.5], "LABEL": "Camera Position" }
  ]
}*/

vec2 aCamara(vec2 uv) {
	float a = RENDERSIZE.x / RENDERSIZE.y;
	float c = IMG_SIZE(camera).y > 1.0 ? IMG_SIZE(camera).x / IMG_SIZE(camera).y : 16.0 / 9.0;
	vec2 p = (uv - 0.5 - posicion) / zoom;
	p.x *= a;
	p /= c > a ? a / c : 1.0;
	return vec2(p.x / c, p.y) + 0.5;
}

// La silueta: de la IA (Person), de lo que brilla (un traje con luz UV) o de lo oscuro (alguien a contraluz).
// Fuera de Person la IA ni se enciende: aquí no se lee cameraMask.
float siluetaEn(vec2 c) {
#if defined(fuente_IS_Bright_UV) || defined(fuente_IS_Dark_Backlight)
	float l = dot(IMG_NORM_PIXEL(camera, c).rgb, vec3(0.299, 0.587, 0.114));
#ifdef fuente_IS_Dark_Backlight
	l = 1.0 - l;
#endif
	return smoothstep(umbral - 0.08, umbral + 0.08, l);
#else
	// La máscara agrandada tiene la orilla borrosa; cortarla a la mitad la deja nítida y redonda.
	return smoothstep(0.3, 0.7, IMG_NORM_PIXEL(cameraMask, c).r);
#endif
}

void main() {
	vec2 c = aCamara(isf_FragNormCoord);
	if (c.x < 0.0 || c.y < 0.0 || c.x > 1.0 || c.y > 1.0) {
		gl_FragColor = vec4(0.0, 0.0, 0.0, soloPersonas ? 0.0 : 1.0);
		return;
	}
	vec3 imagen = IMG_NORM_PIXEL(camera, c).rgb * brillo;
	float m = siluetaEn(c);
	if (verSilueta) imagen = mix(imagen, vec3(0.2, 1.0, 0.6), m * 0.35);
	// Only People: fuera de la persona, transparente (se ve lo que haya abajo).
	gl_FragColor = vec4(imagen, soloPersonas ? m : 1.0);
}
