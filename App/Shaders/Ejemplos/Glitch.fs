/*{
  "DESCRIPTION": "Bloques que brincan, rayas y colores rotos, como una señal digital que falla.",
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
      "DEFAULT": 0.35,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Glitch Amount"
    },
    {
      "NAME": "bloques",
      "TYPE": "float",
      "DEFAULT": 12.0,
      "MIN": 2.0,
      "MAX": 40.0,
      "LABEL": "Blocks"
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
      "NAME": "velocidad",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 4.0,
      "LABEL": "Speed"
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
	float t = floor(TIME * velocidad * 12.0);
	vec2 b = floor(uv * vec2(bloques, bloques * 0.6));
	float pega = step(1.0 - cantidad * 0.6, azar(b + t * 0.37));
	vec2 p = uv;
	p.x += pega * (azar(b.yx + t) - 0.5) * 0.25 * cantidad;
	float fila = floor(uv.y * 180.0);
	float raya = step(1.0 - ruido * 0.15, azar(vec2(fila, t)));
	p.x += raya * (azar(vec2(t, fila)) - 0.5) * 0.1;
	vec2 s = vec2(0.02 * cantidad * (pega + raya) + 0.003 * cantidad, 0.0);
	vec4 c = video(p);
	vec3 e = vec3(video(p + s).r, c.g, video(p - s).b);
	e = mix(e, floor(e * 4.0) / 3.0, pega * step(0.5, azar(b - t)));
	e += (azar(uv * RENDERSIZE + t) - 0.5) * ruido * 0.25;
	gl_FragColor = vec4(mix(video(uv).rgb, e, mezcla), 1.0);
}
