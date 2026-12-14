/*{
  "DESCRIPTION": "Refleja una mitad del video sobre la otra, o en cuatro.",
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
      "NAME": "modo",
      "TYPE": "long",
      "DEFAULT": 0,
      "VALUES": [
        0,
        1,
        2,
        3,
        4
      ],
      "LABELS": [
        "Left to Right",
        "Right to Left",
        "Top to Bottom",
        "Bottom to Top",
        "Four Ways"
      ],
      "LABEL": "Mirror"
    },
    {
      "NAME": "pliegue",
      "TYPE": "float",
      "DEFAULT": 0.5,
      "MIN": 0.2,
      "MAX": 0.8,
      "LABEL": "Fold Position"
    },
    {
      "NAME": "zoom",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.5,
      "MAX": 2.0,
      "LABEL": "Zoom"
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
	vec2 p = (uv - 0.5) / zoom + 0.5;
	float f = pliegue;
	if ((modo == 0 || modo == 4) && p.x > f) p.x = 2.0 * f - p.x;
	if (modo == 1 && p.x < f) p.x = 2.0 * f - p.x;
	if ((modo == 2 || modo == 4) && p.y < f) p.y = 2.0 * f - p.y;
	if (modo == 3 && p.y > f) p.y = 2.0 * f - p.y;
	gl_FragColor = vec4(mix(video(uv).rgb, video(clamp(p, 0.0, 1.0)).rgb, mezcla), 1.0);
}
