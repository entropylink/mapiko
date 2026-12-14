/*{
  "DESCRIPTION": "Polvo de luz que sale del cuerpo de quien baila frente a la cámara: más donde se mueve, y con los golpes de la música. El viento se lo lleva.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Camera"],
  "INPUTS": [
    { "NAME": "camera", "TYPE": "image" },
    { "NAME": "cameraMask", "TYPE": "image" },
    { "NAME": "fuente", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Person", "Bright UV", "Dark Backlight"], "FLAGS": "generate_as_define", "LABEL": "Silhouette From" },
    { "NAME": "umbral", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.05, "MAX": 0.95, "LABEL": "Threshold" },
    { "NAME": "musica", "TYPE": "audioFFT", "SIZE": 16, "ATTACK": 0.0, "DECAY": 0.1, "RELEASE": 0.3 },
    { "NAME": "cantidad", "TYPE": "float", "DEFAULT": 0.1, "MIN": 0.0, "MAX": 1.0, "LABEL": "Amount" },
    { "NAME": "movimiento", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.0, "LABEL": "From Movement" },
    { "NAME": "tamano", "TYPE": "float", "DEFAULT": 0.008, "MIN": 0.002, "MAX": 0.03, "LABEL": "Particle Size" },
    { "NAME": "vida", "TYPE": "float", "DEFAULT": 0.97, "MIN": 0.8, "MAX": 0.995, "LABEL": "Life" },
    { "NAME": "viento", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.5, "LABEL": "Swirl" },
    { "NAME": "subida", "TYPE": "float", "DEFAULT": 0.15, "MIN": -0.5, "MAX": 0.5, "LABEL": "Rise" },
    { "NAME": "paleta", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2, 3], "LABELS": ["Fire", "Ice", "Rainbow", "White"], "LABEL": "Colors" },
    { "NAME": "matiz", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 1.0, "LABEL": "Hue Shift" },
    { "NAME": "brillo", "TYPE": "float", "DEFAULT": 1.2, "MIN": 0.0, "MAX": 3.0, "LABEL": "Brightness" },
    { "NAME": "pulso", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.0, "LABEL": "Music Pulse" },
    { "NAME": "cuerpo", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 1.0, "LABEL": "Body Glow" },
    { "NAME": "zoom", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.3, "MAX": 3.0, "LABEL": "Camera Zoom" },
    { "NAME": "posicion", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.5, -0.5], "MAX": [0.5, 0.5], "LABEL": "Camera Position" }
  ],
  "PASSES": [
    { "TARGET": "mascara", "PERSISTENT": true, "FLOAT": true, "WIDTH": "$WIDTH/4.0", "HEIGHT": "$HEIGHT/4.0" },
    { "TARGET": "polvo", "PERSISTENT": true, "FLOAT": true },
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
	return IMG_NORM_PIXEL(cameraMask, c).r;
#endif
}

float silueta(vec2 uv) {
	vec2 c = aCamara(uv);
	if (c.x < 0.0 || c.y < 0.0 || c.x > 1.0 || c.y > 1.0) return 0.0;
	return siluetaEn(c);
}

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Un viento que da vueltas sin juntar ni vaciar el polvo (el rotacional del ruido).
vec2 remolino(vec2 p) {
	float e = 0.02;
	float t = TIME * 0.15;
	float a = ruido(p * 3.0 + vec2(0.0, e) + t) - ruido(p * 3.0 - vec2(0.0, e) + t);
	float b = ruido(p * 3.0 + vec2(e, 0.0) + t) - ruido(p * 3.0 - vec2(e, 0.0) + t);
	return vec2(a, -b) / (2.0 * e);
}

vec3 colores(float t) {
	if (paleta == 1) return mix(vec3(0.0, 0.35, 1.0), vec3(0.6, 1.0, 1.0), t);
	if (paleta == 2) return 0.55 + 0.45 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
	if (paleta == 3) return vec3(1.0);
	return mix(mix(vec3(1.0, 0.1, 0.45), vec3(1.0, 0.35, 0.05), smoothstep(0.0, 0.5, t)), vec3(1.0, 0.85, 0.2), smoothstep(0.5, 1.0, t));
}

vec3 girarMatiz(vec3 c, float h) {
	float a = h * 6.2831853;
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

void main() {
	vec2 uv = isf_FragNormCoord;
	float paso = clamp(TIMEDELTA * 60.0, 0.0, 4.0);
	if (PASSINDEX == 0) {
		// r: la silueta ahora; g: cuánto se movió (con memoria corta).
		vec4 antes = IMG_NORM_PIXEL(mascara, uv);
		float m = silueta(uv);
		gl_FragColor = vec4(m, max(antes.g * pow(0.85, paso), clamp(abs(m - antes.r) * 4.0, 0.0, 1.0)), 0.0, 1.0);
	} else if (PASSINDEX == 1) {
		float a = RENDERSIZE.x / RENDERSIZE.y;
		vec2 v = remolino(vec2(uv.x * a, uv.y)) * viento * 0.25 + vec2(0.0, subida * 0.5);
		v.x /= a;
		vec4 antes = IMG_NORM_PIXEL(polvo, uv - v * clamp(TIMEDELTA, 0.0, 0.05));
		vec3 c = antes.rgb * pow(vida, paso);

		// Cada casilla del tamaño de una partícula puede soltar una en este cuadro.
		float lado = max(tamano * RENDERSIZE.y, 2.0);
		vec2 casilla = floor(gl_FragCoord.xy / lado);
		vec2 centro = (casilla + 0.5) * lado / RENDERSIZE;
		vec4 m = IMG_NORM_PIXEL(mascara, centro);
		float bajo = (IMG_NORM_PIXEL(musica, vec2(0.05, 0.5)).r + IMG_NORM_PIXEL(musica, vec2(0.15, 0.5)).r) * 0.5;
		float ganas = m.r * (cantidad * 0.04 + movimiento * m.g * 0.5) * (1.0 + pulso * bajo * 3.0) * paso;
		float semilla = floor(TIME * 60.0);
		if (azar(casilla + semilla * 0.618) < ganas) {
			vec2 dentro = gl_FragCoord.xy / lado - casilla - 0.5 - (vec2(azar(casilla + semilla), azar(casilla - semilla)) - 0.5) * 0.4;
			float punto = smoothstep(0.5, 0.15, length(dentro));
			float tono = azar(casilla * 1.7 + semilla) * 0.6 + 0.4 * m.g + TIME * 0.02;
			c += girarMatiz(colores(fract(tono)), matiz) * punto * 1.5;
		}
		gl_FragColor = vec4(min(c, vec3(4.0)), 1.0);
	} else {
		float bajo = IMG_NORM_PIXEL(musica, vec2(0.05, 0.5)).r;
		vec3 c = IMG_NORM_PIXEL(polvo, uv).rgb * brillo * (1.0 + pulso * bajo * 0.6);
		c += girarMatiz(colores(0.3), matiz) * IMG_NORM_PIXEL(mascara, uv).r * cuerpo * 0.35;
		gl_FragColor = vec4(c, 1.0);
	}
}
