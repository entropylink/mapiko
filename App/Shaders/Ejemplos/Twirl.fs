/*{
  "DESCRIPTION": "Tuerce el video en remolino alrededor de un punto.",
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
      "NAME": "torsion",
      "TYPE": "float",
      "DEFAULT": 3.0,
      "MIN": -10.0,
      "MAX": 10.0,
      "LABEL": "Twist"
    },
    {
      "NAME": "radio",
      "TYPE": "float",
      "DEFAULT": 0.5,
      "MIN": 0.1,
      "MAX": 1.0,
      "LABEL": "Radius"
    },
    {
      "NAME": "velocidad",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Spin Speed"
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
	float k = smoothstep(radio, 0.0, length(p));
	p = rot(torsion * k * k * (0.6 + 0.4 * sin(TIME * velocidad))) * p;
	p.x /= a;
	gl_FragColor = vec4(mix(video(uv).rgb, video(centro + p).rgb, mezcla), 1.0);
}
