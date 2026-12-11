/*{
  "DESCRIPTION": "Ondas concéntricas que salen de un centro",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Generador"],
  "INPUTS": [
    { "NAME": "velocidad", "TYPE": "float", "DEFAULT": 1.0, "MIN": 0.0, "MAX": 5.0, "LABEL": "Velocidad" },
    { "NAME": "frecuencia", "TYPE": "float", "DEFAULT": 12.0, "MIN": 1.0, "MAX": 60.0, "LABEL": "Frecuencia" },
    { "NAME": "centro", "TYPE": "point2D", "DEFAULT": [0.5, 0.5], "MIN": [0.0, 0.0], "MAX": [1.0, 1.0], "LABEL": "Centro" },
    { "NAME": "colorA", "TYPE": "color", "DEFAULT": [0.78, 0.96, 0.38, 1.0], "LABEL": "Color A" },
    { "NAME": "colorB", "TYPE": "color", "DEFAULT": [0.05, 0.05, 0.15, 1.0], "LABEL": "Color B" }
  ]
}*/

void main() {
	vec2 p = isf_FragNormCoord - centro;
	p.x *= RENDERSIZE.x / RENDERSIZE.y;
	float d = length(p);
	float onda = 0.5 + 0.5 * sin(d * frecuencia * 6.2831 - TIME * velocidad * 6.2831);
	gl_FragColor = mix(colorB, colorA, smoothstep(0.3, 0.7, onda));
}
