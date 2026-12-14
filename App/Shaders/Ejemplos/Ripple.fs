/*{
  "DESCRIPTION": "Ondas como de agua que salen de un punto.",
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
      "NAME": "onda",
      "TYPE": "float",
      "DEFAULT": 0.4,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Wave Height"
    },
    {
      "NAME": "anillos",
      "TYPE": "float",
      "DEFAULT": 18.0,
      "MIN": 2.0,
      "MAX": 60.0,
      "LABEL": "Rings"
    },
    {
      "NAME": "velocidad",
      "TYPE": "float",
      "DEFAULT": 1.5,
      "MIN": 0.0,
      "MAX": 5.0,
      "LABEL": "Speed"
    },
    {
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Shine"
    },
    {
      "NAME": "centro",
      "TYPE": "point2D",
      "DEFAULT": [
        0.5,
        0.5
      ],
      "MIN": [
        0.0,
        0.0
      ],
      "MAX": [
        1.0,
        1.0
      ],
      "LABEL": "Center"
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
	float a = RENDERSIZE.x / RENDERSIZE.y;
	vec2 p = uv - centro;
	p.x *= a;
	float r = length(p);
	float w = sin(r * anillos * 6.2831853 - TIME * velocidad * 4.0);
	vec2 dir = r > 0.0001 ? p / r : vec2(0.0);
	dir.x /= a;
	vec3 e = video(uv + dir * w * onda * 0.015).rgb * (1.0 + w * brillo * 0.25 * onda);
	gl_FragColor = vec4(mix(video(uv).rgb, e, mezcla), 1.0);
}
