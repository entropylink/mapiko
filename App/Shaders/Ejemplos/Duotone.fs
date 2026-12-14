/*{
  "DESCRIPTION": "El video en dos colores: uno para las sombras y otro para la luz.",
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
      "NAME": "colorA",
      "TYPE": "color",
      "DEFAULT": [
        0.12,
        0.0,
        0.35,
        1.0
      ],
      "LABEL": "Shadows"
    },
    {
      "NAME": "colorB",
      "TYPE": "color",
      "DEFAULT": [
        1.0,
        0.85,
        0.2,
        1.0
      ],
      "LABEL": "Highlights"
    },
    {
      "NAME": "contraste",
      "TYPE": "float",
      "DEFAULT": 1.3,
      "MIN": 0.5,
      "MAX": 3.0,
      "LABEL": "Contrast"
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
	float l = clamp((luz(video(uv).rgb) - 0.5) * contraste + 0.5, 0.0, 1.0);
	vec3 e = girarMatiz(mix(colorA.rgb, colorB.rgb, l), matiz);
	gl_FragColor = vec4(mix(video(uv).rgb, e, mezcla), 1.0);
}
