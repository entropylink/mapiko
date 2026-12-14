/*{
  "DESCRIPTION": "El video en puntos de imprenta: grandes en la luz, chicos en la sombra.",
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
      "NAME": "tamano",
      "TYPE": "float",
      "DEFAULT": 0.012,
      "MIN": 0.004,
      "MAX": 0.05,
      "LABEL": "Dot Size"
    },
    {
      "NAME": "angulo",
      "TYPE": "float",
      "DEFAULT": 0.125,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Angle"
    },
    {
      "NAME": "papel",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Paper"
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
	float lado = max(tamano * RENDERSIZE.y, 2.0);
	float g = angulo * 6.2831853;
	vec2 q = rot(g) * gl_FragCoord.xy / lado;
	vec2 celda = floor(q) + 0.5;
	vec3 c = video(rot(-g) * celda * lado / RENDERSIZE).rgb;
	float r = sqrt(luz(c)) * 0.72;
	float punto = smoothstep(r, r - 0.08, length(fract(q) - 0.5));
	vec3 tinta = c / max(luz(c), 0.25);
	gl_FragColor = vec4(mix(video(uv).rgb, mix(vec3(papel), tinta, punto), mezcla), 1.0);
}
