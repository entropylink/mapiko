/*{
  "DESCRIPTION": "Cinta de video vieja: líneas, ruido, temblor y colores corridos.",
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
      "NAME": "lineas",
      "TYPE": "float",
      "DEFAULT": 0.5,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Scanline Detail"
    },
    {
      "NAME": "ruido",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Noise"
    },
    {
      "NAME": "onda",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Wave Wobble"
    },
    {
      "NAME": "sangrado",
      "TYPE": "float",
      "DEFAULT": 0.4,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Color Bleed"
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

void main() {
	vec2 uv = isf_FragNormCoord;
	float t = TIME;
	float temblor = sin(uv.y * 8.0 + t * 2.0) * 0.003 * onda + (azar(vec2(floor(uv.y * 240.0), floor(t * 30.0))) - 0.5) * 0.004 * ruido;
	vec2 p = uv + vec2(temblor, 0.0);
	float b = 0.006 * sangrado;
	vec3 c = vec3(video(p + vec2(b, 0.0)).r, video(p).g, video(p - vec2(b, 0.0)).b);
	c *= 1.0 - lineas * 0.35 * (0.5 + 0.5 * sin(uv.y * RENDERSIZE.y * 1.5));
	c += (azar(uv * RENDERSIZE + fract(t) * 100.0) - 0.5) * ruido * 0.2;
	c += smoothstep(0.03, 0.0, abs(fract(uv.y * 0.5 - t * 0.1) - 0.5)) * ruido * 0.3;
	gl_FragColor = vec4(mix(video(uv).rgb, c, mezcla), 1.0);
}
