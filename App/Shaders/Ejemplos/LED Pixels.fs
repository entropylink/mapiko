/*{
  "DESCRIPTION": "El video hecho de puntos de luz, como una pantalla de LEDs.",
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
      "DEFAULT": 0.015,
      "MIN": 0.004,
      "MAX": 0.08,
      "LABEL": "Pixel Size"
    },
    {
      "NAME": "redondez",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Roundness"
    },
    {
      "NAME": "hueco",
      "TYPE": "float",
      "DEFAULT": 0.2,
      "MIN": 0.0,
      "MAX": 0.8,
      "LABEL": "Gap"
    },
    {
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 1.3,
      "MIN": 0.0,
      "MAX": 3.0,
      "LABEL": "Brightness"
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
	vec2 casilla = floor(gl_FragCoord.xy / lado);
	vec3 c = video((casilla + 0.5) * lado / RENDERSIZE).rgb;
	vec2 d = (gl_FragCoord.xy / lado - casilla - 0.5) * 2.0;
	float forma = mix(max(abs(d.x), abs(d.y)), length(d), redondez);
	float borde = 1.0 - hueco;
	float punto = smoothstep(borde, borde - 0.15, forma);
	gl_FragColor = vec4(mix(video(uv).rgb, c * punto * brillo, mezcla), 1.0);
}
