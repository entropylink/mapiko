/*{
  "DESCRIPTION": "Partículas finas de luz que salen del cuerpo de quien baila frente a la cámara, cada una con su lugar, su velocidad y su vida. Salen del contorno y de lo que se mueve, se llevan el impulso del movimiento y el aire las deshace. El fondo es transparente: se pone encima de cualquier otra superficie o efecto. Ligero: cinco pases, uno solo del tamaño completo.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Camera"],
  "INPUTS": [
    { "NAME": "camera", "TYPE": "image" },
    { "NAME": "cameraMask", "TYPE": "image" },
    { "NAME": "fuente", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Person", "Bright UV", "Dark Backlight"], "FLAGS": "generate_as_define", "LABEL": "Silhouette From" },
    { "NAME": "umbral", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.05, "MAX": 0.95, "LABEL": "Threshold" },
    { "NAME": "musica", "TYPE": "audioFFT", "SIZE": 16, "ATTACK": 0.0, "DECAY": 0.1, "RELEASE": 0.3 },
    { "NAME": "cantidad", "TYPE": "float", "DEFAULT": 0.2, "MIN": 0.0, "MAX": 1.0, "LABEL": "From Body" },
    { "NAME": "bordes", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.0, "LABEL": "From Outline" },
    { "NAME": "movimiento", "TYPE": "float", "DEFAULT": 0.8, "MIN": 0.0, "MAX": 1.0, "LABEL": "From Movement" },
    { "NAME": "lanzar", "TYPE": "float", "DEFAULT": 0.7, "MIN": 0.0, "MAX": 2.0, "LABEL": "Follow Movement" },
    { "NAME": "dispersion", "TYPE": "float", "DEFAULT": 0.3, "MIN": 0.0, "MAX": 1.0, "LABEL": "Spread" },
    { "NAME": "duracion", "TYPE": "float", "DEFAULT": 1.2, "MIN": 0.2, "MAX": 6.0, "LABEL": "Life (s)" },
    { "NAME": "radio", "TYPE": "float", "DEFAULT": 0.9, "MIN": 0.3, "MAX": 2.0, "LABEL": "Particle Size" },
    { "NAME": "cola", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.0, "LABEL": "Tail" },
    { "NAME": "viento", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.0, "MAX": 1.5, "LABEL": "Swirl" },
    { "NAME": "subida", "TYPE": "float", "DEFAULT": 0.15, "MIN": -0.5, "MAX": 0.5, "LABEL": "Rise" },
    { "NAME": "freno", "TYPE": "float", "DEFAULT": 0.3, "MIN": 0.0, "MAX": 1.0, "LABEL": "Air" },
    { "NAME": "paleta", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2, 3], "LABELS": ["Fire", "Ice", "Rainbow", "White"], "LABEL": "Colors" },
    { "NAME": "matiz", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 1.0, "LABEL": "Hue Shift" },
    { "NAME": "brillo", "TYPE": "float", "DEFAULT": 1.3, "MIN": 0.0, "MAX": 3.0, "LABEL": "Brightness" },
    { "NAME": "pulso", "TYPE": "float", "DEFAULT": 0.6, "MIN": 0.0, "MAX": 1.0, "LABEL": "Music Pulse" },
    { "NAME": "contorno", "TYPE": "float", "DEFAULT": 0.45, "MIN": 0.0, "MAX": 1.0, "LABEL": "Outline" },
    { "NAME": "cuerpo", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 1.0, "LABEL": "Body Glow" },
    { "NAME": "transparente", "TYPE": "bool", "DEFAULT": true, "LABEL": "See Through" },
    { "NAME": "sombra", "TYPE": "float", "DEFAULT": 0.5, "MIN": 0.0, "MAX": 1.0, "LABEL": "Contrast" },
    { "NAME": "zoom", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.3, "MAX": 3.0, "LABEL": "Camera Zoom" },
    { "NAME": "posicion", "TYPE": "point2D", "DEFAULT": [0.0, 0.0], "MIN": [-0.5, -0.5], "MAX": [0.5, 0.5], "LABEL": "Camera Position" }
  ],
  "PASSES": [
    { "TARGET": "mascara", "PERSISTENT": true, "FLOAT": true, "WIDTH": "floor($WIDTH/4.0)", "HEIGHT": "floor($HEIGHT/4.0)" },
    { "TARGET": "copia", "FLOAT": true, "WIDTH": "floor($WIDTH/4.0)", "HEIGHT": "floor($HEIGHT/4.0)" },
    { "TARGET": "estado", "PERSISTENT": true, "FLOAT": true, "WIDTH": "floor($WIDTH/4.0)", "HEIGHT": "floor($HEIGHT/4.0)" },
    { "TARGET": "datos", "PERSISTENT": true, "FLOAT": true, "WIDTH": "floor($WIDTH/4.0)", "HEIGHT": "floor($HEIGHT/4.0)" },
    { }
  ]
}*/

// Cómo funciona: una rejilla de un cuarto del tamaño de la superficie (casillas de 4 × 4 puntos). Cada casilla
// guarda a lo más una partícula: en `estado`, dónde está dentro de la casilla y su velocidad (en casillas por
// cuadro); en `datos`, su vida, su color, su tamaño y qué tan rápido se apaga. En cada cuadro, cada casilla busca
// entre sus vecinas (hasta 2 casillas) la partícula que va a caer en ella. Así se mueven partículas de verdad,
// nítidas, sin el borrón de arrastrar una imagen. Las dos búsquedas (la de `estado` y la de `datos`) hacen la misma
// cuenta con los datos del cuadro anterior; `copia` guarda el `estado` de antes para la segunda. Solo el último
// pase es del tamaño completo, y ahí cada punto mira nueve casillas.

const int ALCANCE = 2;

vec2 aCamara(vec2 uv) {
	float a = RENDERSIZE.x / RENDERSIZE.y;
	float c = IMG_SIZE(camera).y > 1.0 ? IMG_SIZE(camera).x / IMG_SIZE(camera).y : 16.0 / 9.0;
	vec2 p = (uv - 0.5 - posicion) / zoom;
	p.x *= a;
	p /= c > a ? a / c : 1.0;
	return vec2(p.x / c, p.y) + 0.5;
}

// La silueta tal cual, de 0 a 1 con su orilla suave: de la IA (Person), de lo que brilla (un traje con luz UV)
// o de lo oscuro (alguien a contraluz). Fuera de Person la IA ni se enciende: aquí no se lee cameraMask.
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

float siluetaCruda(vec2 uv) {
	vec2 c = aCamara(uv);
	if (c.x < 0.0 || c.y < 0.0 || c.x > 1.0 || c.y > 1.0) return 0.0;
	return siluetaEn(c);
}

// Nítida: la máscara agrandada tiene la orilla borrosa; cortarla a la mitad la deja limpia y redonda.
float silueta(vec2 uv) {
	return smoothstep(0.3, 0.7, siluetaCruda(uv));
}

float azar(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Un viento que da vueltas sin juntar ni vaciar (el rotacional del ruido). `p` en la superficie, con su aspecto.
vec2 remolino(vec2 p) {
	float e = 0.05;
	float t = TIME * 0.12;
	vec2 q = p * 2.5 + vec2(t, -t * 0.7);
	float a = ruido(q + vec2(0.0, e)) - ruido(q - vec2(0.0, e));
	float b = ruido(q + vec2(e, 0.0)) - ruido(q - vec2(e, 0.0));
	return vec2(a, -b) / (2.0 * e);
}

float bajo() {
	return (IMG_NORM_PIXEL(musica, vec2(0.05, 0.5)).r + IMG_NORM_PIXEL(musica, vec2(0.15, 0.5)).r) * 0.5;
}

vec3 colores(float t) {
	if (paleta == 1) return mix(mix(vec3(0.05, 0.25, 1.0), vec3(0.2, 0.8, 1.0), smoothstep(0.0, 0.6, t)), vec3(0.9, 1.0, 1.0), smoothstep(0.6, 1.0, t));
	if (paleta == 2) return 0.55 + 0.45 * cos(6.2831853 * (t + vec3(0.0, 0.33, 0.67)));
	if (paleta == 3) return vec3(1.0);
	return mix(mix(vec3(1.0, 0.12, 0.4), vec3(1.0, 0.4, 0.06), smoothstep(0.0, 0.5, t)), vec3(1.0, 0.88, 0.3), smoothstep(0.5, 1.0, t));
}

vec3 girarMatiz(vec3 c, float h) {
	float a = h * 6.2831853;
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

// El estado de una casilla en el cuadro anterior; `deCopia` en la segunda búsqueda, cuando `estado` ya es el nuevo.
vec4 estadoEn(ivec2 p, bool deCopia) {
	return deCopia ? IMG_TEXEL_FETCH(copia, p, 0) : IMG_TEXEL_FETCH(estado, p, 0);
}

// La velocidad de la partícula de la casilla `n` (con su estado `e`) después de este cuadro: el aire (el remolino
// y la subida) la va llevando; con más Air, más pronto deja el impulso con el que salió.
vec2 fuerzas(ivec2 n, vec4 e, float paso, vec2 rejilla) {
	vec2 lugar = (vec2(n) + 0.5 + e.xy) / rejilla;
	float a = rejilla.x / rejilla.y;
	// En alturas de la superficie por segundo, pasado a casillas por cuadro.
	vec2 aire = (remolino(vec2(lugar.x * a, lugar.y)) * viento * 0.06 + vec2(0.0, subida * 0.4)) * rejilla.y / 60.0;
	vec2 v = mix(e.zw, aire, 1.0 - pow(1.0 - (0.01 + freno * 0.08), paso));
	// A lo más 1.9 casillas por cuadro: más lejos, la búsqueda ya no la encuentra.
	float rapidez = length(v * paso);
	if (rapidez > 1.9) v *= 1.9 / rapidez;
	return v;
}

// La búsqueda: qué partícula cae en la casilla `c` en este cuadro. Da su estado nuevo y sus datos; vida 0 si
// ninguna cae ahí.
void buscar(ivec2 c, bool deCopia, float paso, out vec4 nuevo, out vec4 dato) {
	ivec2 tam = ivec2(IMG_SIZE(estado));
	vec2 rejilla = vec2(tam);
	nuevo = vec4(0.0);
	dato = vec4(0.0);
	for (int dy = -ALCANCE; dy <= ALCANCE; dy++) {
		for (int dx = -ALCANCE; dx <= ALCANCE; dx++) {
			ivec2 n = c + ivec2(dx, dy);
			if (n.x < 0 || n.y < 0 || n.x >= tam.x || n.y >= tam.y) continue;
			vec4 d = IMG_TEXEL_FETCH(datos, n, 0);
			if (d.x <= 0.0) continue;
			vec4 e = estadoEn(n, deCopia);
			// Primero sin el aire (cambia poco en un cuadro): casi todas las vecinas quedan lejos y no se calculan.
			vec2 aprox = vec2(dx, dy) + e.xy + e.zw * paso;
			if (abs(aprox.x) > 1.3 || abs(aprox.y) > 1.3) continue;
			vec2 v = fuerzas(n, e, paso, rejilla);
			vec2 llega = vec2(dx, dy) + e.xy + v * paso;
			if (abs(llega.x) > 0.5 || abs(llega.y) > 0.5) continue;
			float vidaNueva = d.x - paso * d.w / (60.0 * duracion);
			if (vidaNueva <= 0.0) continue;
			// Si caen dos, se queda la de más vida.
			if (vidaNueva > dato.x) {
				nuevo = vec4(llega, v);
				dato = vec4(vidaNueva, d.yzw);
			}
		}
	}
	// Una casilla vacía puede soltar una partícula nueva: del cuerpo, de su orilla y de lo que se mueve.
	if (dato.x <= 0.0) {
		vec4 m = IMG_TEXEL_FETCH(mascara, c, 0);
		if (m.r > 0.01 || m.g > 0.01) {
			// Qué tan orilla es: cuánto cambia la silueta de una casilla a la otra.
			float mx1 = IMG_TEXEL_FETCH(mascara, min(c + ivec2(1, 0), tam - 1), 0).r;
			float mx0 = IMG_TEXEL_FETCH(mascara, max(c - ivec2(1, 0), ivec2(0)), 0).r;
			float my1 = IMG_TEXEL_FETCH(mascara, min(c + ivec2(0, 1), tam - 1), 0).r;
			float my0 = IMG_TEXEL_FETCH(mascara, max(c - ivec2(0, 1), ivec2(0)), 0).r;
			float orilla = clamp(length(vec2(mx1 - mx0, my1 - my0)), 0.0, 1.0);
			float semilla = float(FRAMEINDEX % 4096);
			vec2 h = vec2(c) + vec2(semilla * 17.13, semilla * 3.71);
			float b = bajo();
			float ganas = (cantidad * 0.02 * m.r + bordes * 0.2 * orilla + movimiento * 0.2 * m.g)
			            * (1.0 + pulso * b * 3.0) * paso;
			if (azar(h) < ganas) {
				vec2 dentro = vec2(azar(h + 1.3), azar(h + 2.7)) - 0.5;
				float angulo = azar(h + 4.1) * 6.2831853;
				float fuerza = dispersion * (0.3 + 0.9 * azar(h + 5.9)) * (1.0 + pulso * b);
				vec2 v = m.ba * lanzar + vec2(cos(angulo), sin(angulo)) * fuerza;
				float rapidez = length(v * paso);
				if (rapidez > 1.9) v *= 1.9 / rapidez;
				nuevo = vec4(dentro * 0.8, v);
				float tono = fract(azar(h + 7.7) * 0.55 + 0.45 * m.g + TIME * 0.015);
				dato = vec4(1.0, tono, 0.6 + 0.8 * azar(h + 8.3), 0.7 + 0.6 * azar(h + 9.1));
			}
		}
	}
}

void main() {
	float paso = clamp(TIMEDELTA * 60.0, 0.0, 3.0);
	ivec2 c = ivec2(gl_FragCoord.xy);
	if (PASSINDEX == 0) {
		// r: la silueta ahora; g: cuánto se movió, con memoria corta; ba: hacia dónde se mueve el cuerpo aquí, en
		// casillas por cuadro (el flujo normal: la orilla avanza hacia donde la silueta crece).
		vec2 uv = gl_FragCoord.xy / RENDERSIZE;
		vec2 un = 1.0 / RENDERSIZE;
		float m = silueta(uv);
		vec2 g = vec2(silueta(uv + vec2(un.x, 0.0)) - silueta(uv - vec2(un.x, 0.0)),
		              silueta(uv + vec2(0.0, un.y)) - silueta(uv - vec2(0.0, un.y))) * 0.5;
		vec4 antes = IMG_TEXEL_FETCH(mascara, c, 0);
		float cambio = m - antes.r;
		float mov = max(antes.g * pow(0.7, paso), clamp(abs(cambio) * 4.0, 0.0, 1.0));
		vec2 v = antes.ba * pow(0.9, paso);
		if (abs(cambio) > 0.02) {
			vec2 estimado = -cambio * g / (dot(g, g) + 0.02);
			float largo = length(estimado);
			if (largo > 1.9) estimado *= 1.9 / largo;
			v = mix(v, estimado, 0.6);
		}
		gl_FragColor = vec4(m, mov, v);
	} else if (PASSINDEX == 1) {
		gl_FragColor = IMG_TEXEL_FETCH(estado, c, 0);
	} else if (PASSINDEX == 2) {
		vec4 nuevo, dato;
		buscar(c, false, paso, nuevo, dato);
		gl_FragColor = nuevo;
	} else if (PASSINDEX == 3) {
		vec4 nuevo, dato;
		buscar(c, true, paso, nuevo, dato);
		gl_FragColor = dato;
	} else {
		// Cada partícula como un punto fino con una cola corta hacia atrás. Cada punto de la pantalla mira las
		// nueve casillas a su alrededor.
		vec2 uv = isf_FragNormCoord;
		vec2 rejilla = IMG_SIZE(estado);
		vec2 q = uv * rejilla;
		ivec2 casilla = ivec2(floor(q));
		float puntosPorCasilla = RENDERSIZE.y / rejilla.y;
		vec3 color = vec3(0.0);
		// Una orilla oscura de un punto alrededor de cada partícula: encima de un video o un shader con mucho
		// color, las oscurece un poco alrededor y así resaltan.
		float oscuro = 0.0;
		for (int dy = -1; dy <= 1; dy++) {
			for (int dx = -1; dx <= 1; dx++) {
				ivec2 n = casilla + ivec2(dx, dy);
				if (n.x < 0 || n.y < 0 || n.x >= int(rejilla.x) || n.y >= int(rejilla.y)) continue;
				vec4 d = IMG_TEXEL_FETCH(datos, n, 0);
				if (d.x <= 0.0) continue;
				vec4 e = IMG_TEXEL_FETCH(estado, n, 0);
				vec2 atras = -e.zw * paso * cola * 1.5;
				float largo = length(atras);
				if (largo > 0.9) atras *= 0.9 / largo;
				vec2 rel = q - (vec2(n) + 0.5 + e.xy);
				float t = clamp(dot(rel, atras) / max(dot(atras, atras), 1e-5), 0.0, 1.0);
				float dist = length(rel - atras * t) * puntosPorCasilla;
				float r = radio * d.z * (0.5 + 0.5 * d.x);
				float punto = clamp(r + 0.5 - dist, 0.0, 1.0) * (1.0 - 0.7 * t);
				// Recién nacida brilla más: lo que sale ahora del cuerpo marca su forma de este momento.
				float luz = punto * smoothstep(0.0, 0.25, d.x) * (0.35 + 0.65 * d.x + 1.2 * smoothstep(0.88, 1.0, d.x));
				color += girarMatiz(colores(d.y), matiz) * luz;
				oscuro = max(oscuro, clamp(r + 1.5 - dist, 0.0, 1.0) * smoothstep(0.0, 0.25, d.x));
			}
		}
		float b = bajo();
		color *= brillo * (1.0 + pulso * b * 0.6);
		// La orilla del cuerpo, fina y del mismo ancho en toda la superficie, para que la figura se lea siempre.
		float crudo = siluetaCruda(uv);
		vec3 tinte = girarMatiz(colores(0.35), matiz);
		if (contorno > 0.0) {
			float linea = 1.0 - smoothstep(0.8, 2.0, abs(crudo - 0.5) / max(fwidth(crudo), 1e-4));
			color += tinte * linea * contorno * (1.0 + pulso * b);
		}
		color += tinte * smoothstep(0.3, 0.7, crudo) * cuerpo * 0.35;
		// Donde se juntan muchas, la luz satura suave y conserva su color en vez de quemarse en blanco.
		vec3 sobra = max(color - 0.6, 0.0);
		color = min(color, 0.6) + 0.4 * (1.0 - exp(-sobra / 0.4));
		if (transparente) {
			// Transparente donde no hay luz: encima de otra superficie se suma como luz, con la mezcla Normal.
			float luz = max(max(color.r, color.g), color.b);
			float a = max(luz, oscuro * sombra * 0.6);
			gl_FragColor = vec4(a > 0.001 ? color / a : vec3(0.0), a);
		} else {
			gl_FragColor = vec4(color, 1.0);
		}
	}
}
