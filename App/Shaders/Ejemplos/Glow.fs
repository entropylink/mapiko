/*{
  "DESCRIPTION": "Lo más brillante del video resplandece.",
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
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 3.0,
      "LABEL": "Glow"
    },
    {
      "NAME": "umbral",
      "TYPE": "float",
      "DEFAULT": 0.55,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Threshold"
    },
    {
      "NAME": "extension",
      "TYPE": "float",
      "DEFAULT": 0.015,
      "MIN": 0.002,
      "MAX": 0.05,
      "LABEL": "Spread"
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
	vec3 g = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float k = float(i);
		vec2 o = vec2(cos(k * 2.39996) * RENDERSIZE.y / RENDERSIZE.x, sin(k * 2.39996)) * sqrt((k + 0.5) / 24.0) * extension;
		vec3 s = video(uv + o).rgb;
		g += s * smoothstep(umbral, umbral + 0.2, luz(s));
	}
	vec3 c = video(uv).rgb;
	gl_FragColor = vec4(mix(c, c + g / 24.0 * brillo * 2.0, mezcla), 1.0);
}
