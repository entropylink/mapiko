/*{
  "DESCRIPTION": "Caleidoscopio sobre una imagen o video: prueba de entradas de imagen",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Efecto"],
  "INPUTS": [
    { "NAME": "inputImage", "TYPE": "image", "LABEL": "Imagen" },
    { "NAME": "lados", "TYPE": "float", "DEFAULT": 6.0, "MIN": 2.0, "MAX": 16.0, "LABEL": "Lados" },
    { "NAME": "giro", "TYPE": "float", "DEFAULT": 0.1, "MIN": -1.0, "MAX": 1.0, "LABEL": "Giro" }
  ]
}*/

void main() {
	vec2 p = isf_FragNormCoord - 0.5;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * giro;
	float sector = 6.2831 / lados;
	a = mod(a, sector);
	a = abs(a - sector * 0.5);
	vec2 q = 0.5 + r * vec2(cos(a), sin(a));
	vec4 c = IMG_NORM_PIXEL(inputImage, clamp(q, 0.0, 1.0));
	if (IMG_SIZE(inputImage).x <= 1.0) c = vec4(q, 0.5 + 0.5 * sin(TIME), 1.0);
	gl_FragColor = c;
}
