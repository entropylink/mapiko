/*{
  "DESCRIPTION": "Rebana el video en tiras que se corren.",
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
      "NAME": "corrimiento",
      "TYPE": "float",
      "DEFAULT": 0.08,
      "MIN": 0.0,
      "MAX": 0.5,
      "LABEL": "Shift Amount"
    },
    {
      "NAME": "rebanadas",
      "TYPE": "float",
      "DEFAULT": 16.0,
      "MIN": 2.0,
      "MAX": 80.0,
      "LABEL": "Slices"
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
      "NAME": "modo",
      "TYPE": "long",
      "DEFAULT": 0,
      "VALUES": [
        0,
        1
      ],
      "LABELS": [
        "Horizontal",
        "Vertical"
      ],
      "LABEL": "Direction"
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
	float banda = floor((modo == 1 ? uv.x : uv.y) * rebanadas);
	float t = TIME * velocidad;
	float d = (azar(vec2(banda, floor(t * 2.0))) - 0.5) * 2.0 * corrimiento + sin(banda * 1.7 + t * 3.0) * corrimiento * 0.3;
	vec2 p = fract(modo == 1 ? uv + vec2(0.0, d) : uv + vec2(d, 0.0));
	gl_FragColor = vec4(mix(video(uv).rgb, video(p).rgb, mezcla), 1.0);
}
