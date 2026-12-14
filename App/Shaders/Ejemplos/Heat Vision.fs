/*{
  "DESCRIPTION": "El brillo del video pintado con una paleta: fuego, hielo, neón o arcoíris.",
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
      "NAME": "paleta",
      "TYPE": "long",
      "DEFAULT": 0,
      "VALUES": [
        0,
        1,
        2,
        3
      ],
      "LABELS": [
        "Fire",
        "Ice",
        "Neon",
        "Rainbow"
      ],
      "LABEL": "Colors"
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
      "NAME": "contraste",
      "TYPE": "float",
      "DEFAULT": 1.4,
      "MIN": 0.5,
      "MAX": 3.0,
      "LABEL": "Contrast"
    },
    {
      "NAME": "ciclo",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Color Speed"
    },
    {
      "NAME": "mezcla",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Master/Mix"
    }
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

vec3 colores(float t) {
	if (paleta == 1) return mix(vec3(0.0, 0.02, 0.15), mix(vec3(0.0, 0.45, 1.0), vec3(0.85, 1.0, 1.0), smoothstep(0.5, 1.0, t)), smoothstep(0.0, 0.5, t));
	if (paleta == 2) return mix(vec3(0.05, 0.0, 0.15), mix(vec3(1.0, 0.0, 0.8), vec3(0.0, 1.0, 0.9), smoothstep(0.45, 1.0, t)), smoothstep(0.0, 0.45, t));
	if (paleta == 3) return tono(t * 0.85) * smoothstep(0.0, 0.15, t);
	return mix(mix(vec3(0.0), vec3(0.85, 0.05, 0.1), smoothstep(0.0, 0.35, t)), mix(vec3(1.0, 0.5, 0.0), vec3(1.0, 1.0, 0.7), smoothstep(0.7, 1.0, t)), smoothstep(0.35, 0.7, t));
}

void main() {
	vec2 uv = isf_FragNormCoord;
	float l = clamp((luz(video(uv).rgb) - 0.5) * contraste + 0.5, 0.0, 1.0);
	float t = paleta == 3 ? fract(l + TIME * ciclo * 0.2) : l;
	vec3 e = girarMatiz(colores(t), matiz + (paleta == 3 ? 0.0 : TIME * ciclo * 0.2));
	gl_FragColor = vec4(mix(video(uv).rgb, e, mezcla), 1.0);
}
