/*{
  "DESCRIPTION": "La silueta de quien baila frente a la cámara en neón, con ecos que se alejan y cambian de color.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Camera"],
  "INPUTS": [
    { "NAME": "camera", "TYPE": "image" },
    { "NAME": "cameraMask", "TYPE": "image" },
    { "NAME": "fuente", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Person", "Bright UV", "Dark Backlight"], "FLAGS": "generate_as_define", "LABEL": "Silhouette From" },
    { "NAME": "umbral", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.05, "MAX": 0.95, "LABEL": "Threshold" },
    { "NAME": "musica", "TYPE": "audioFFT", "SIZE": 16, "ATTACK": 0.0, "DECAY": 0.1, "RELEASE": 0.3 },
    { "NAME": "estela", "TYPE": "float", "DEFAULT": 0.93, "MIN": 0.0, "MAX": 0.99, "LABEL": "Trail" },
    { "NAME": "grosor", "TYPE": "float", "DEFAULT": 0.006, "MIN": 0.001, "MAX": 0.03, "LABEL": "Line Width" },
    { "NAME": "relleno", "TYPE": "float", "DEFAULT": 0.15, "MIN": 0.0, "MAX": 1.0, "LABEL": "Fill" },
    { "NAME": "alejar", "TYPE": "float", "DEFAULT": 0.25, "MIN": -1.0, "MAX": 1.0, "LABEL": "Echo Zoom" },
    { "NAME": "deriva", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.3, -0.3], "MAX": [0.3, 0.3], "LABEL": "Echo Drift" },
    { "NAME": "ciclo", "TYPE": "float", "DEFAULT": 0.1, "MIN": 0.0, "MAX": 1.0, "LABEL": "Color Cycle" },
    { "NAME": "matiz", "TYPE": "float", "DEFAULT": 0.55, "MIN": 0.0, "MAX": 1.0, "LABEL": "Hue" },
    { "NAME": "brillo", "TYPE": "float", "DEFAULT": 1.3, "MIN": 0.0, "MAX": 3.0, "LABEL": "Brightness" },
    { "NAME": "pulso", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.0, "MAX": 1.0, "LABEL": "Music Pulse" },
    { "NAME": "zoom", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.3, "MAX": 3.0, "LABEL": "Camera Zoom" },
    { "NAME": "posicion", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.5, -0.5], "MAX": [0.5, 0.5], "LABEL": "Camera Position" }
  ],
  "PASSES": [
    { "TARGET": "eco", "PERSISTENT": true, "FLOAT": true },
    { }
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

float silueta(vec2 uv) {
	vec2 c = aCamara(uv);
	if (c.x < 0.0 || c.y < 0.0 || c.x > 1.0 || c.y > 1.0) return 0.0;
	return siluetaEn(c);
}

vec3 tono(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void main() {
	vec2 uv = isf_FragNormCoord;
	if (PASSINDEX == 0) {
		float paso = clamp(TIMEDELTA * 60.0, 0.0, 4.0);
		// Lo de antes, un poco más lejos y corrido: así los ecos se separan del cuerpo.
		vec2 atras = (uv - 0.5) * (1.0 + alejar * 0.01 * paso) + 0.5 - deriva * 0.01 * paso;
		vec3 antes = IMG_NORM_PIXEL(eco, atras).rgb * pow(estela, paso);

		float m = silueta(uv);
		vec2 d = vec2(grosor * RENDERSIZE.y / RENDERSIZE.x, grosor);
		float vecinos = (silueta(uv + vec2(d.x, 0.0)) + silueta(uv - vec2(d.x, 0.0))
		              + silueta(uv + vec2(0.0, d.y)) + silueta(uv - vec2(0.0, d.y))) * 0.25;
		float linea = smoothstep(0.05, 0.35, abs(m - vecinos) * 2.0);
		float bajo = IMG_NORM_PIXEL(musica, vec2(0.05, 0.5)).r;
		vec3 c = tono(matiz + TIME * ciclo * 0.2) * (linea + m * relleno) * (1.0 + pulso * bajo * 1.5);
		gl_FragColor = vec4(max(antes, c), 1.0);
	} else {
		vec3 c = IMG_NORM_PIXEL(eco, uv).rgb * brillo;
		// Transparente donde no hay luz: solo se ve lo que sale de la persona, encima de lo que haya abajo.
		float a = min(max(max(c.r, c.g), c.b), 1.0);
		gl_FragColor = vec4(a > 0.001 ? c / max(max(c.r, c.g), c.b) : vec3(0.0), a);
	}
}
