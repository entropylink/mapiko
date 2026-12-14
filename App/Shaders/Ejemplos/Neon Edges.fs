/*{
  "DESCRIPTION": "Los bordes del video en neón, con el color girando.",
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
      "DEFAULT": 1.6,
      "MIN": 0.0,
      "MAX": 4.0,
      "LABEL": "Glow"
    },
    {
      "NAME": "detalle",
      "TYPE": "float",
      "DEFAULT": 0.5,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Edge Detail"
    },
    {
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.55,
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
      "NAME": "relleno",
      "TYPE": "float",
      "DEFAULT": 0.15,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Video Fill"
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
	vec2 d = 1.5 / RENDERSIZE;
	float tl = luz(video(uv + vec2(-d.x, d.y)).rgb), tc = luz(video(uv + vec2(0.0, d.y)).rgb), tr = luz(video(uv + d).rgb);
	float ml = luz(video(uv - vec2(d.x, 0.0)).rgb), mr = luz(video(uv + vec2(d.x, 0.0)).rgb);
	float bl = luz(video(uv - d).rgb), bc = luz(video(uv - vec2(0.0, d.y)).rgb), br = luz(video(uv + vec2(d.x, -d.y)).rgb);
	float gx = tr + 2.0 * mr + br - tl - 2.0 * ml - bl;
	float gy = tl + 2.0 * tc + tr - bl - 2.0 * bc - br;
	float umbral = mix(0.6, 0.04, detalle);
	float linea = smoothstep(umbral, umbral * 1.5 + 0.02, length(vec2(gx, gy)));
	vec3 e = tono(matiz + TIME * ciclo * 0.2 + uv.y * 0.2) * linea * brillo + video(uv).rgb * relleno;
	gl_FragColor = vec4(mix(video(uv).rgb, e, mezcla), 1.0);
}
