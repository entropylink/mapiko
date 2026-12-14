/*{
  "DESCRIPTION": "El video adentro de sí mismo una y otra vez, como un túnel por el que se avanza.",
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
      "NAME": "marco",
      "TYPE": "float",
      "DEFAULT": 0.75,
      "MIN": 0.4,
      "MAX": 0.9,
      "LABEL": "Frame Size"
    },
    {
      "NAME": "viaje",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Travel Speed"
    },
    {
      "NAME": "giro",
      "TYPE": "float",
      "DEFAULT": 0.15,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Spin"
    },
    {
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.04,
      "MIN": 0.0,
      "MAX": 0.3,
      "LABEL": "Hue Shift"
    },
    {
      "NAME": "estela",
      "TYPE": "float",
      "DEFAULT": 0.85,
      "MIN": 0.3,
      "MAX": 1.0,
      "LABEL": "Trail"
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
      "TARGET": "tunel",
      "PERSISTENT": true,
      "FLOAT": true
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

// Cada vuelta del túnel es la de afuera, más chica y girada. Al avanzar se acerca hasta que una vuelta ocupa el
// lugar de la de afuera, y vuelve a empezar sin que se note.
vec2 vuelta(vec2 p, float a, float k) {
	p.x *= a;
	p = rot(giro * 0.4 * k) * p * pow(marco, k);
	p.x /= a;
	return p;
}

void main() {
	vec2 uv = isf_FragNormCoord;
	float a = RENDERSIZE.x / RENDERSIZE.y;
	if (PASSINDEX == 0) {
		// Afuera, el video; adentro del marco, todo lo de antes en chico: así se repite hacia el centro.
		vec2 q = vuelta(uv - 0.5, a, -1.0);
		if (abs(q.x) < 0.5 && abs(q.y) < 0.5) {
			gl_FragColor = vec4(girarMatiz(IMG_NORM_PIXEL(tunel, q + 0.5).rgb, matiz) * estela, 1.0);
		} else {
			gl_FragColor = vec4(video(uv).rgb, 1.0);
		}
	} else {
		vec2 p = vuelta(uv - 0.5, a, fract(TIME * viaje * 0.5)) + 0.5;
		gl_FragColor = vec4(mix(video(uv).rgb, IMG_NORM_PIXEL(tunel, p).rgb, mezcla), 1.0);
	}
}
