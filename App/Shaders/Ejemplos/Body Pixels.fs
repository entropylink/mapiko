/*{
  "DESCRIPTION": "Quien baila frente a la cámara, hecho de pixeles de luz que dejan estela y laten con la música. Usa la cámara USB (la Brio) o la del iPad.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Camera"],
  "INPUTS": [
    { "NAME": "camera", "TYPE": "image" },
    { "NAME": "cameraMask", "TYPE": "image" },
    { "NAME": "fuente", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Person", "Bright UV", "Dark Backlight"], "FLAGS": "generate_as_define", "LABEL": "Silhouette From" },
    { "NAME": "umbral", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.05, "MAX": 0.95, "LABEL": "Threshold" },
    { "NAME": "musica", "TYPE": "audioFFT", "SIZE": 16, "ATTACK": 0.0, "DECAY": 0.1, "RELEASE": 0.3 },
    { "NAME": "celda", "TYPE": "float", "DEFAULT": 0.025, "MIN": 0.008, "MAX": 0.08, "LABEL": "Pixel Size" },
    { "NAME": "estela", "TYPE": "float", "DEFAULT": 0.92, "MIN": 0.0, "MAX": 0.985, "LABEL": "Trail" },
    { "NAME": "redondez", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.0, "MAX": 1.0, "LABEL": "Roundness" },
    { "NAME": "hueco", "TYPE": "float", "DEFAULT": 0.2, "MIN": 0.0, "MAX": 0.7, "LABEL": "Gap" },
    { "NAME": "paleta", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2, 3], "LABELS": ["Fire", "Ice", "Neon", "White"], "LABEL": "Colors" },
    { "NAME": "matiz", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 1.0, "LABEL": "Hue Shift" },
    { "NAME": "brillo", "TYPE": "float", "DEFAULT": 1.3, "MIN": 0.0, "MAX": 3.0, "LABEL": "Brightness" },
    { "NAME": "pulso", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.0, "MAX": 1.0, "LABEL": "Music Pulse" },
    { "NAME": "fondo", "TYPE": "float", "DEFAULT": 0.03, "MIN": 0.0, "MAX": 0.3, "LABEL": "Empty Pixels" },
    { "NAME": "zoom", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.3, "MAX": 3.0, "LABEL": "Camera Zoom" },
    { "NAME": "posicion", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.5, -0.5], "MAX": [0.5, 0.5], "LABEL": "Camera Position" }
  ],
  "PASSES": [
    { "TARGET": "huella", "PERSISTENT": true, "FLOAT": true, "WIDTH": "$WIDTH/4.0", "HEIGHT": "$HEIGHT/4.0" },
    { }
  ]
}*/

// La cámara entera dentro de la superficie, sin deformarla, con su zoom y su posición.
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

vec3 colores(float t) {
	t = clamp(t, 0.0, 1.0);
	if (paleta == 1) return mix(mix(vec3(0.02, 0.05, 0.35), vec3(0.0, 0.45, 1.0), smoothstep(0.0, 0.45, t)),
	                            mix(vec3(0.1, 0.9, 1.0), vec3(0.9, 1.0, 1.0), smoothstep(0.75, 1.0, t)), smoothstep(0.4, 0.8, t));
	if (paleta == 2) return mix(mix(vec3(0.35, 0.0, 0.7), vec3(1.0, 0.1, 0.75), smoothstep(0.0, 0.5, t)),
	                            mix(vec3(0.1, 1.0, 0.8), vec3(0.85, 1.0, 0.95), smoothstep(0.8, 1.0, t)), smoothstep(0.5, 0.85, t));
	if (paleta == 3) return vec3(0.25 + 0.75 * t);
	vec3 c = mix(vec3(0.25, 0.0, 0.45), vec3(0.95, 0.1, 0.55), smoothstep(0.0, 0.35, t));
	c = mix(c, vec3(1.0, 0.25, 0.05), smoothstep(0.3, 0.6, t));
	c = mix(c, vec3(1.0, 0.8, 0.1), smoothstep(0.6, 0.85, t));
	return mix(c, vec3(1.0, 1.0, 0.75), smoothstep(0.9, 1.0, t));
}

vec3 girarMatiz(vec3 c, float h) {
	float a = h * 6.2831853;
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

void main() {
	if (PASSINDEX == 0) {
		// r: presencia con estela; g: movimiento; b: la silueta de este cuadro.
		vec2 uv = isf_FragNormCoord;
		vec2 d = 1.5 / RENDERSIZE;
		float m = 0.4 * silueta(uv) + 0.15 * (silueta(uv + vec2(d.x, 0.0)) + silueta(uv - vec2(d.x, 0.0))
		        + silueta(uv + vec2(0.0, d.y)) + silueta(uv - vec2(0.0, d.y)));
		vec4 antes = IMG_NORM_PIXEL(huella, uv);
		float paso = clamp(TIMEDELTA * 60.0, 0.0, 4.0);
		float presencia = max(antes.r * pow(estela, paso), m);
		float movimiento = max(antes.g * pow(0.88, paso), clamp(abs(m - antes.b) * 3.0, 0.0, 1.0));
		gl_FragColor = vec4(presencia, movimiento, m, 1.0);
	} else {
		float lado = max(celda * RENDERSIZE.y, 3.0);
		vec2 celdaXY = floor(gl_FragCoord.xy / lado);
		vec2 centro = (celdaXY + 0.5) * lado / RENDERSIZE;
		vec2 un = vec2(lado) / RENDERSIZE;
		vec4 h = IMG_NORM_PIXEL(huella, centro);
		// Qué tan adentro del cuerpo está la celda: el centro amarillo, la orilla roja.
		float adentro = (IMG_NORM_PIXEL(huella, centro + vec2(un.x, 0.0)).b + IMG_NORM_PIXEL(huella, centro - vec2(un.x, 0.0)).b
		              + IMG_NORM_PIXEL(huella, centro + vec2(0.0, un.y)).b + IMG_NORM_PIXEL(huella, centro - vec2(0.0, un.y)).b) * 0.25;
		float v = clamp(h.r, 0.0, 1.0);
		float bajo = (IMG_NORM_PIXEL(musica, vec2(0.05, 0.5)).r + IMG_NORM_PIXEL(musica, vec2(0.15, 0.5)).r) * 0.5;
		float t = v * (0.45 + 0.4 * adentro * h.b) + 0.3 * h.g + 0.25 * pulso * bajo * v;

		// Un pixel redondeado que se encoge al apagarse.
		vec2 p = gl_FragCoord.xy / lado - celdaXY - 0.5;
		float tam = (1.0 - hueco) * 0.5 * (v > 0.02 ? 0.55 + 0.45 * v : 0.7);
		float r = redondez * tam;
		float dist = length(max(abs(p) - (tam - r), 0.0)) - r;
		float forma = smoothstep(1.2 / lado, -1.2 / lado, dist);

		vec3 c = girarMatiz(colores(t), matiz) * brillo * (0.3 + 0.7 * v) * (1.0 + pulso * bajo * 1.5);
		vec3 vacio = girarMatiz(vec3(0.35, 0.2, 0.6), matiz) * fondo;
		c = mix(vacio, c, smoothstep(0.02, 0.08, v)) * forma;
		// Transparente donde no hay luz: solo se ve lo que sale de la persona, encima de lo que haya abajo.
		float a = min(max(max(c.r, c.g), c.b), 1.0);
		gl_FragColor = vec4(a > 0.001 ? c / max(max(c.r, c.g), c.b) : vec3(0.0), a);
	}
}
