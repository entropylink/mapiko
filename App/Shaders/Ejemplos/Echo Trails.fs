/*{
  "DESCRIPTION": "Lo que se mueve deja ecos que se alejan, giran y cambian de color.",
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
      "NAME": "estela",
      "TYPE": "float",
      "DEFAULT": 0.9,
      "MIN": 0.0,
      "MAX": 0.98,
      "LABEL": "Trail"
    },
    {
      "NAME": "alejar",
      "TYPE": "float",
      "DEFAULT": 0.3,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Echo Zoom"
    },
    {
      "NAME": "giro",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Echo Spin"
    },
    {
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.01,
      "MIN": 0.0,
      "MAX": 0.1,
      "LABEL": "Echo Hue"
    },
    {
      "NAME": "mezcla",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Master/Mix"
    }
  ],
  "PASSES": [
    {
      "TARGET": "eco",
      "PERSISTENT": true,
      "FLOAT": true
    },
    {}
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
	if (PASSINDEX == 0) {
		float paso = clamp(TIMEDELTA * 60.0, 0.0, 4.0);
		float a = RENDERSIZE.x / RENDERSIZE.y;
		vec2 p = uv - 0.5;
		p.x *= a;
		p = rot(giro * 0.01 * paso) * p * (1.0 - alejar * 0.01 * paso);
		p.x /= a;
		p += 0.5;
		float dentro = step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
		vec3 antes = girarMatiz(IMG_NORM_PIXEL(eco, p).rgb, matiz * paso) * pow(estela, paso) * dentro;
		gl_FragColor = vec4(max(video(uv).rgb, antes), 1.0);
	} else {
		gl_FragColor = vec4(mix(video(uv).rgb, IMG_NORM_PIXEL(eco, uv).rgb, mezcla), 1.0);
	}
}
