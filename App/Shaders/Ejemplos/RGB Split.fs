/*{
  "DESCRIPTION": "Separa el rojo, el verde y el azul del video.",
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
      "DEFAULT": 0.012,
      "MIN": 0.0,
      "MAX": 0.06,
      "LABEL": "Amount"
    },
    {
      "NAME": "angulo",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Angle"
    },
    {
      "NAME": "giro",
      "TYPE": "float",
      "DEFAULT": 0.1,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Spin"
    },
    {
      "NAME": "onda",
      "TYPE": "float",
      "DEFAULT": 0.2,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Wave Wobble"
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
	float a = (angulo + TIME * giro) * 6.2831853;
	float w = 1.0 + onda * sin(uv.y * 25.0 + TIME * 4.0);
	vec2 d = vec2(cos(a) * RENDERSIZE.y / RENDERSIZE.x, sin(a)) * cantidad * w;
	vec4 c = video(uv);
	vec3 e = vec3(video(uv + d).r, c.g, video(uv - d).b);
	gl_FragColor = vec4(mix(c.rgb, e, mezcla), 1.0);
}
