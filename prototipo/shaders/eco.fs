/*{
  "DESCRIPTION": "Un punto que deja estela: prueba de pases con memoria entre cuadros",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Generador"],
  "INPUTS": [
    { "NAME": "estela", "TYPE": "float", "DEFAULT": 0.96, "MIN": 0.8, "MAX": 0.995, "LABEL": "Estela" },
    { "NAME": "tamano", "TYPE": "float", "DEFAULT": 0.04, "MIN": 0.005, "MAX": 0.2, "LABEL": "Tamaño" },
    { "NAME": "color", "TYPE": "color", "DEFAULT": [0.31, 0.85, 1.0, 1.0], "LABEL": "Color" }
  ],
  "PASSES": [
    { "TARGET": "memoria", "PERSISTENT": true, "FLOAT": true },
    { }
  ]
}*/

void main() {
	if (PASSINDEX == 0) {
		vec4 antes = IMG_THIS_PIXEL(memoria) * estela;
		vec2 punto = vec2(0.5 + 0.35 * cos(TIME * 1.3), 0.5 + 0.35 * sin(TIME * 2.1));
		vec2 p = isf_FragNormCoord - punto;
		p.x *= RENDERSIZE.x / RENDERSIZE.y;
		float brillo = smoothstep(tamano, tamano * 0.5, length(p));
		gl_FragColor = max(antes, color * brillo);
	} else {
		gl_FragColor = vec4(IMG_NORM_PIXEL(memoria, isf_FragNormCoord).rgb, 1.0);
	}
}
