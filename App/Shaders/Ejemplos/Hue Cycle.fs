/*{
  "DESCRIPTION": "Gira los colores del video, con saturación, contraste y brillo.",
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
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Hue"
    },
    {
      "NAME": "ciclo",
      "TYPE": "float",
      "DEFAULT": 0.1,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Color Speed"
    },
    {
      "NAME": "saturacion",
      "TYPE": "float",
      "DEFAULT": 1.2,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Saturation"
    },
    {
      "NAME": "contraste",
      "TYPE": "float",
      "DEFAULT": 1.1,
      "MIN": 0.5,
      "MAX": 2.0,
      "LABEL": "Contrast"
    },
    {
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 2.0,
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
	vec3 c = girarMatiz(video(uv).rgb, matiz + TIME * ciclo * 0.1);
	c = mix(vec3(luz(c)), c, saturacion);
	c = ((c - 0.5) * contraste + 0.5) * brillo;
	gl_FragColor = vec4(mix(video(uv).rgb, clamp(c, 0.0, 4.0), mezcla), 1.0);
}
