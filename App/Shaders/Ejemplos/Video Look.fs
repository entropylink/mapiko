/*{
  "DESCRIPTION": "Lo básico para tocar un video en vivo: tamaño, inclinación, espejo, posición, color, deformación, velocidad y dirección, como un disco de DJ. Cada slider puede ir con la música o con un loop. Speed y Scratch mueven el video mismo.",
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
      "NAME": "velocidad",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Playback/Speed"
    },
    {
      "NAME": "scratch",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Playback/Scratch: Forward ↔ Backward"
    },
    {
      "NAME": "zoom",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.25,
      "MAX": 2.0,
      "LABEL": "Size/Zoom"
    },
    {
      "NAME": "giro",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": -45.0,
      "MAX": 45.0,
      "LABEL": "Size/Tilt"
    },
    {
      "NAME": "espejo_h",
      "TYPE": "bool",
      "DEFAULT": false,
      "LABEL": "Size/Flip Left–Right"
    },
    {
      "NAME": "espejo_v",
      "TYPE": "bool",
      "DEFAULT": false,
      "LABEL": "Size/Flip Up–Down"
    },
    {
      "NAME": "orillas",
      "TYPE": "long",
      "DEFAULT": 0,
      "VALUES": [
        0,
        1,
        2
      ],
      "LABELS": [
        "See Through",
        "Repeat",
        "Mirror"
      ],
      "LABEL": "Size/Outside the Video"
    },
    {
      "NAME": "px",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Position/Left–Right"
    },
    {
      "NAME": "py",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": -1.0,
      "MAX": 1.0,
      "LABEL": "Position/Down–Up"
    },
    {
      "NAME": "matiz",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Color/Hue"
    },
    {
      "NAME": "saturacion",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Color/Saturation"
    },
    {
      "NAME": "brillo",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Color/Brightness"
    },
    {
      "NAME": "contraste",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 2.0,
      "LABEL": "Color/Contrast"
    },
    {
      "NAME": "warp",
      "TYPE": "float",
      "DEFAULT": 0.0,
      "MIN": 0.0,
      "MAX": 1.0,
      "LABEL": "Warp/Amount"
    },
    {
      "NAME": "warp_tipo",
      "TYPE": "long",
      "DEFAULT": 0,
      "VALUES": [
        0,
        1,
        2
      ],
      "LABELS": [
        "Waves",
        "Ripple",
        "Twist"
      ],
      "LABEL": "Warp/Style"
    },
    {
      "NAME": "ondas",
      "TYPE": "float",
      "DEFAULT": 4.0,
      "MIN": 1.0,
      "MAX": 16.0,
      "LABEL": "Warp/Wave Count"
    },
    {
      "NAME": "warp_vel",
      "TYPE": "float",
      "DEFAULT": 1.0,
      "MIN": 0.0,
      "MAX": 5.0,
      "LABEL": "Warp/Speed"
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

// Speed y Scratch no se usan aquí: Mapiko los lee de este efecto y se los da al reproductor del video
// (Scratch: 0 hacia adelante, ½ quieto, 1 hacia atrás).

mat2 rot(float a) { return mat2(cos(a), sin(a), -sin(a), cos(a)); }
vec3 girarMatiz(vec3 c, float h) {
	float a = h * 6.2831853;
	vec3 k = vec3(0.57735);
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}

void main() {
	vec2 uv = isf_FragNormCoord;
	float asp = RENDERSIZE.x / max(RENDERSIZE.y, 1.0);
	// Centrado y en unidades del alto, para que girar y deformar no estiren.
	vec2 p = uv - 0.5;
	p.x *= asp;
	p -= vec2(px * asp, py) * 0.5;
	p = rot(radians(giro)) * p;
	p /= max(zoom, 0.01);

	float t = TIME * warp_vel;
	if (warp > 0.0) {
		float r = length(p);
		if (warp_tipo == 0) {
			p.x += sin(p.y * ondas * 3.0 + t * 2.0) * warp * 0.06;
			p.y += sin(p.x * ondas * 3.0 + t * 1.7) * warp * 0.06;
		} else if (warp_tipo == 1) {
			p += p / max(r, 0.0001) * sin(r * ondas * 6.0 - t * 3.0) * warp * 0.04;
		} else {
			p = rot(warp * 2.5 * exp(-r * r * 3.0) * (0.6 + 0.4 * sin(t))) * p;
		}
	}

	p.x /= asp;
	vec2 q = p + 0.5;
	if (espejo_h) q.x = 1.0 - q.x;
	if (espejo_v) q.y = 1.0 - q.y;
	bool fuera = q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0;
	if (orillas == 1) q = fract(q);
	else if (orillas == 2) q = 1.0 - abs(mod(q, 2.0) - 1.0);

	vec4 c = IMG_NORM_PIXEL(inputImage, q);
	if (orillas == 0 && fuera) c = vec4(0.0);
	vec3 col = girarMatiz(c.rgb, matiz);
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturacion);
	col = max((col - 0.5) * contraste + 0.5, 0.0) * brillo;
	gl_FragColor = mix(IMG_NORM_PIXEL(inputImage, uv), vec4(col, c.a), mezcla);
}
