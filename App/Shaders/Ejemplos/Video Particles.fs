/*{
  "DESCRIPTION": "Lo brillante del video suelta polvo de luz que sube y se arremolina.",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": [
    "Effect"
  ],
  "INPUTS": [
    {
      "NAME": "inputImage",
      "TYPE": "image"
    },
    {
      "NAME": "cantidad",
      "TYPE": "float",
      "DEFAULT": 0.15,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Amount"
    },
    {
      "NAME": "umbral",
      "TYPE": "float",
      "DEFAULT": 0.55,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Threshold"
    },
    {
      "NAME": "vida",
      "TYPE": "float",
      "DEFAULT": 0.96,
      "MIN": 0.8,
      "MAX": 0.995,
      "LABEL": "Life"
    },
    {
      "NAME": "viento",
      "TYPE": "float",
      "DEFAULT": 0.6,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Swirl"
    },
    {
      "NAME": "subida",
      "TYPE": "float",
      "DEFAULT": 0.2,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Rise"
    },
    {
      "NAME": "tamano",
      "TYPE": "float",
      "DEFAULT": 0.008,
      "MIN": 0.003,
      "MAX": 0.03,
      "LABEL": "Particle Size"
    },
    {
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Hue Shift"
    },
    {
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 1.2,
      "MIN": 0.0,
      "MAX": 3.0,
      "LABEL": "Brightness"
    },
    {
      "NAME": "fondo",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Video Underneath"
    },
    {
      "NAME": "mezcla",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Master/Mix"
    }
  ],
  "PASSES": [
    {
      "TARGET": "polvo",
      "PERSISTENT": true,
      "FLOAT": true,
      "WIDTH": "$WIDTH/2.0",
      "HEIGHT": "$HEIGHT/2.0"
    },
    {}
  ]
}*/

vec4 video(vec2 p) { return IMG_NORM_PIXEL(inputImage, p); }
float luz(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float azar(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
mat2 rot(float a) { return mat2(cos(a), sin(a), -sin(a), cos(a)); }
vec3 tono(float h) { return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
vec3 girarMatiz(vec3 c, float h) {
	float a = h * 6.2831853;
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 remolino(vec2 p) {
	float e = 0.02;
	float t = TIME * 0.15;
	float a = ruido(p * 3.0 + vec2(0.0, e) + t) - ruido(p * 3.0 - vec2(0.0, e) + t);
	float b = ruido(p * 3.0 + vec2(e, 0.0) + t) - ruido(p * 3.0 - vec2(e, 0.0) + t);
	return vec2(a, -b) / (2.0 * e);
}

void main() {
	vec2 uv = isf_FragNormCoord;
	if (PASSINDEX == 0) {
		float paso = clamp(TIMEDELTA * 60.0, 0.0, 4.0);
		float a = RENDERSIZE.x / RENDERSIZE.y;
		vec2 v = remolino(vec2(uv.x * a, uv.y)) * viento * 0.25 + vec2(0.0, subida * 0.5);
		v.x /= a;
		vec3 c = IMG_NORM_PIXEL(polvo, uv - v * clamp(TIMEDELTA, 0.0, 0.05)).rgb * pow(vida, paso);
		float lado = max(tamano * RENDERSIZE.y, 2.0);
		vec2 casilla = floor(gl_FragCoord.xy / lado);
		vec3 fuente = video((casilla + 0.5) * lado / RENDERSIZE).rgb;
		float semilla = floor(TIME * 60.0);
		float ganas = smoothstep(umbral, umbral + 0.15, luz(fuente)) * cantidad * 0.08 * paso;
		if (azar(casilla + semilla * 0.618) < ganas) {
			vec2 dentro = gl_FragCoord.xy / lado - casilla - 0.5;
			c += girarMatiz(fuente / max(luz(fuente), 0.2), matiz) * smoothstep(0.5, 0.15, length(dentro)) * 1.5;
		}
		gl_FragColor = vec4(min(c, vec3(4.0)), 1.0);
	} else {
		vec3 c = video(uv).rgb;
		vec3 e = c * fondo + IMG_NORM_PIXEL(polvo, uv).rgb * brillo;
		gl_FragColor = vec4(mix(c, e, mezcla), 1.0);
	}
}
