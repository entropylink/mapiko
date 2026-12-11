/*{
  "DESCRIPTION": "Rayas que se desplazan, con ángulo y modo",
  "CREDIT": "Mapiko",
  "ISFVSN": "2",
  "CATEGORIES": ["Generador"],
  "INPUTS": [
    { "NAME": "ancho", "TYPE": "float", "DEFAULT": 0.1, "MIN": 0.01, "MAX": 0.5, "LABEL": "Ancho" },
    { "NAME": "angulo", "TYPE": "float", "DEFAULT": 0.0, "MIN": 0.0, "MAX": 360.0, "LABEL": "Ángulo" },
    { "NAME": "velocidad", "TYPE": "float", "DEFAULT": 0.2, "MIN": -2.0, "MAX": 2.0, "LABEL": "Velocidad" },
    { "NAME": "invertir", "TYPE": "bool", "DEFAULT": false, "LABEL": "Invertir" },
    { "NAME": "modo", "TYPE": "long", "DEFAULT": 0, "VALUES": [0, 1, 2], "LABELS": ["Duras", "Suaves", "Arcoíris"], "LABEL": "Modo" },
    { "NAME": "destello", "TYPE": "event", "LABEL": "Destello" }
  ]
}*/

void main() {
	float a = radians(angulo);
	vec2 p = gl_FragCoord.xy / RENDERSIZE.y;
	float t = dot(p, vec2(cos(a), sin(a))) / ancho - TIME * velocidad;
	float f = fract(t);
	vec3 c;
	if (modo == 0) c = vec3(step(0.5, f));
	else if (modo == 1) c = vec3(0.5 + 0.5 * sin(t * 6.2831));
	else c = 0.5 + 0.5 * cos(6.2831 * (floor(t) * 0.13 + vec3(0.0, 0.33, 0.67)));
	if (invertir) c = 1.0 - c;
	if (destello) c = vec3(1.0);
	gl_FragColor = vec4(c, 1.0);
}
