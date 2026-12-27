// Shaders de la salida. La malla viene de mallaDeDibujo (MapikoCore): posición en pixeles del proyector,
// (u, v) del contenido y el w de la homografía. Multiplicar la posición de recorte por w hace que la GPU
// interpole (u, v) con perspectiva exacta.
//
// Todos los fragmentos dan el color ya multiplicado por su alfa (rgb * a, a): así la suma, la pantalla y
// multiplicar salen del blending de la GPU (ver Motor.swift) sin cambiar los shaders.
#include <metal_stdlib>
using namespace metal;

// Mismo orden y tamaño que VerticeDeDibujo en Swift: cinco Float seguidos, 20 bytes.
struct Vertice {
    float x, y, u, v, w;
};

// Mismo orden y tamaño que Estilo en Motor.swift.
struct Estilo {
    int forma;          // 0 cuadro o línea, 1 círculo, 2 triángulo, 3 máscara, 4 máscara invertida
    float difuminado;   // fracción del contenido; 0 = borde duro
    float opacidad;     // 0 a 1
    float tiempo;       // segundos, para los generadores
    float4 recorte;     // qué parte de la imagen se usa: x, y, ancho, alto (0 a 1)
    int generador;      // cuál, en el orden de Generador.allCases
    float matiz;        // vueltas que se gira el tono (0 no cambia nada)
    float4 tinte;       // rgb del tinte y cuánto se tiñe (a, de 0 a 1)
    float4 acomodoS;    // de (u, v) de la superficie a s del contenido: s = x·u + y·v + z (ver matrizDeAcomodo)
    float4 acomodoT;    // y a t: t = x·u + y·v + z
    int mascara;        // 0 no es máscara, 1 en gris, 2 en color, 3 en gris invertida, 4 en color invertida
    int recortar;       // 1: la forma con esquinas redondeadas viene en la textura 1, del tamaño del lienzo
    float2 lienzo;      // el tamaño del lienzo en pixeles, para leer esa textura
    // Don't Distort y One Picture: el contenido va por lugar del lienzo y no por superficie. Los tres renglones de la
    // matriz que pasa de un pixel del lienzo a (s, t) (ver CajaPlana); planoW en ceros = por superficie, como siempre.
    float4 planoS, planoT, planoW;
};

struct Fragmento {
    float4 posicion [[position]];
    float2 uv;
    // Dónde cae en el lienzo, en pixeles. Sin perspectiva: es un lugar en la pantalla, no en el contenido.
    float2 pix [[center_no_perspective]];
};

vertex Fragmento vertice(const device Vertice *vertices [[buffer(0)]],
                         constant float4 &zona [[buffer(1)]],
                         uint id [[vertex_id]]) {
    // zona: el rectángulo del lienzo que se ve (x, y, ancho, alto en pixeles); todo el lienzo, salvo en la lupa.
    Vertice p = vertices[id];
    float2 r = (float2(p.x, p.y) - zona.xy) / zona.zw;
    float2 ndc = float2(r.x * 2.0 - 1.0, 1.0 - r.y * 2.0);
    Fragmento f;
    f.posicion = float4(ndc * p.w, 0.0, p.w);
    f.uv = float2(p.u, p.v);
    f.pix = float2(p.x, p.y);
    return f;
}

// Cuánto se ve de cada punto: el círculo recorta la elipse inscrita, y el difuminado suaviza la orilla.
// Es la misma regla del prototipo.
static float orilla(float2 uv, constant Estilo &e) {
    if (e.forma == 1) {
        float d = 1.0 - length(uv - 0.5) * 2.0;
        return smoothstep(0.0, max(e.difuminado, fwidth(d)), d);
    }
    if (e.forma == 0 && e.difuminado > 0.0) {
        float o = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
        return smoothstep(0.0, e.difuminado, o);
    }
    return 1.0;
}

// Gira el tono alrededor del eje de los grises (Rodrigues): el gris no cambia y una vuelta lo deja igual.
// Es la misma cuenta que girarMatiz en MapikoCore (Pistas.swift), que se prueba en Windows.
static float3 girarMatiz(float3 c, float vueltas) {
    if (vueltas == 0.0) return c;
    float a = vueltas * 6.28318530718;
    float3 k = float3(0.57735026919);
    float cs = cos(a), sn = sin(a);
    return saturate(c * cs + cross(k, c) * sn + k * dot(k, c) * (1.0 - cs));
}

// Teñir y luego girar el tono: así un contenido en blanco y negro también cambia de color con la música.
// Es la misma cuenta que tenir y girarMatiz en MapikoCore.
static float3 colorear(float3 c, constant Estilo &e) {
    if (e.tinte.a > 0.0) {
        float brillo = dot(c, float3(0.2126, 0.7152, 0.0722));
        c = mix(c, brillo * e.tinte.rgb, saturate(e.tinte.a));
    }
    return girarMatiz(c, e.matiz);
}

// Una superficie con mezcla de máscara: cuánto deja pasar de lo de abajo, por canal. Su tubería multiplica
// lo de abajo por esto (ver Motor.swift), así que lo negro tapa y lo blanco deja pasar. Lo casi negro y lo casi
// blanco cuentan del todo, para que un video comprimido tape sin fantasma. Es la misma cuenta que
// pasoDeMascara en MapikoCore (Pistas.swift).
static float3 pasoDeMascara(float3 c, int m) {
    float3 v = (m == 1 || m == 3) ? float3(dot(c, float3(0.2126, 0.7152, 0.0722))) : c;
    v = saturate((v - 0.02) / 0.96);
    return m >= 3 ? 1.0 - v : v;
}

// El color listo para el blending, multiplicado por `a` (lo que se ve de ese punto con la opacidad). En una
// máscara, `a` es cuánto tapa: fuera de la superficie o donde el contenido es transparente no tapa nada.
static float4 listo(float3 color, float a, constant Estilo &e) {
    float3 c = colorear(color, e);
    if (e.mascara != 0) c = pasoDeMascara(c, e.mascara);
    return float4(c * a, a);
}

// Cuánto queda dentro de la orilla redondeada (1 si la superficie no se redondea).
static float dentroDeLaForma(Fragmento f, constant Estilo &e, texture2d<float> forma, sampler muestreo) {
    return e.recortar != 0 ? forma.sample(muestreo, f.pix / e.lienzo).r : 1.0;
}

static float4 premultiplicado(float3 color, Fragmento f, constant Estilo &e, texture2d<float> forma, sampler muestreo) {
    return listo(color, orilla(f.uv, e) * e.opacidad * dentroDeLaForma(f, e, forma, muestreo), e);
}

// Qué punto del contenido (0 a 1) cae aquí.
static float2 lugarDelContenido(Fragmento f, constant Estilo &e) {
    if (any(e.planoW.xyz != 0.0)) {
        float3 p = float3(f.pix, 1.0);
        return float2(dot(e.planoS.xyz, p), dot(e.planoT.xyz, p)) / dot(e.planoW.xyz, p);
    }
    float3 uv1 = float3(f.uv, 1.0);
    return float2(dot(e.acomodoS.xyz, uv1), dot(e.acomodoT.xyz, uv1));
}

fragment float4 conTextura(Fragmento f [[stage_in]],
                           constant Estilo &e [[buffer(0)]],
                           texture2d<float> textura [[texture(0)]],
                           texture2d<float> forma [[texture(1)]],
                           sampler muestreo [[sampler(0)]]) {
    // Primero cómo entra el contenido en la superficie (llenar, caber, zoom, corrido, girado), luego el recorte.
    float2 ac = lugarDelContenido(f, e);
    // Fuera del contenido (al caber, alejar o correrlo) queda vacío; con un pixel de orilla suave.
    float2 dentro = smoothstep(float2(-0.5), float2(0.5), min(ac, 1.0 - ac) / max(fwidth(ac), float2(1e-5)));
    float2 st = e.recorte.xy + ac * e.recorte.zw;
    // El alfa de la textura también cuenta: un PNG con transparencia o un shader que deja huecos.
    float4 c = textura.sample(muestreo, st);
    return listo(c.rgb, orilla(f.uv, e) * e.opacidad * saturate(c.a) * dentro.x * dentro.y
                 * dentroDeLaForma(f, e, forma, muestreo), e);
}

// Máscara: negro encima de lo de abajo. La forma, con su orilla difuminada, viene dibujada en la textura.
fragment float4 tapa(Fragmento f [[stage_in]],
                     constant Estilo &e [[buffer(0)]],
                     texture2d<float> forma [[texture(0)]],
                     sampler muestreo [[sampler(0)]]) {
    float a = forma.sample(muestreo, f.uv).r;
    return float4(0.0, 0.0, 0.0, (e.forma == 4 ? 1.0 - a : a) * e.opacidad);
}

fragment float4 blanco(Fragmento f [[stage_in]], constant Estilo &e [[buffer(0)]],
                       texture2d<float> forma [[texture(1)]], sampler muestreo [[sampler(0)]]) {
    return premultiplicado(float3(1.0), f, e, forma, muestreo);
}

// Rejilla de 8×8 sobre la superficie, borde grueso y una flecha arriba: sirve para alinear las esquinas
// con la pieza real y ver si la perspectiva está bien (las líneas deben quedar rectas sobre la pieza).
fragment float4 alineacion(Fragmento f [[stage_in]], constant Estilo &e [[buffer(0)]],
                           texture2d<float> forma [[texture(1)]], sampler muestreo [[sampler(0)]]) {
    float2 celdas = f.uv * 8.0;
    float2 ancho = fwidth(celdas);
    float2 d = abs(fract(celdas + 0.5) - 0.5) / ancho;
    float linea = 1.0 - min(min(d.x, d.y), 1.0);

    float2 orilla = min(f.uv, 1.0 - f.uv) / fwidth(f.uv);
    float borde = 1.0 - clamp(min(orilla.x, orilla.y) - 2.0, 0.0, 1.0);
    if (e.forma != 0) borde = 0.0;

    // Flecha en el centro de la orilla de arriba, con la punta en la orilla: dice dónde queda "arriba" del contenido.
    float2 c = f.uv - float2(0.5, 0.0);
    float arriba = step(abs(c.x) * 2.0, c.y) * step(c.y, 0.08);

    float3 color = float3(0.04);
    color = mix(color, float3(0.659, 0.827, 0.0), linea * 0.85);
    color = mix(color, float3(1.0), max(borde, arriba));
    return premultiplicado(color, f, e, forma, muestreo);
}

// MARK: Generadores: contenido que se dibuja solo. Dependen de la posición en la superficie y del tiempo.

static float3 tono(float h) {
    return clamp(abs(fract(h + float3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

static float azar(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

// Ruido suave: el azar de las cuatro esquinas de la celda, mezclado con curva.
static float ruidoSuave(float2 p) {
    float2 i = floor(p), q = fract(p);
    float2 u = q * q * (3.0 - 2.0 * q);
    return mix(mix(azar(i), azar(i + float2(1, 0)), u.x), mix(azar(i + float2(0, 1)), azar(i + 1.0), u.x), u.y);
}

fragment float4 generador(Fragmento f [[stage_in]], constant Estilo &e [[buffer(0)]],
                          texture2d<float> forma [[texture(1)]], sampler muestreo [[sampler(0)]]) {
    float2 uv = lugarDelContenido(f, e);
    float t = e.tiempo;
    float3 color = float3(0.0);
    switch (e.generador) {
    case 0: {  // ondas: plasma de colores
        float v = sin(uv.x * 9.0 + t) + sin(uv.y * 7.0 - t * 1.3) + sin((uv.x + uv.y) * 6.0 + t * 0.7)
                + sin(length(uv - 0.5) * 14.0 - t * 2.0);
        color = tono(v * 0.125 + t * 0.05);
        break;
    }
    case 1: {  // franjas blancas en diagonal que avanzan
        float d = (uv.x + uv.y) * 8.0 - t * 0.8;
        float w = fwidth(d);
        color = float3(smoothstep(0.5 - w, 0.5 + w, abs(fract(d) - 0.5) * 2.0));
        break;
    }
    case 2:  // arcoíris que recorre la superficie
        color = tono(uv.x - t * 0.1);
        break;
    case 3: {  // ruido gris que se mueve, en tres escalas
        float2 p = uv * 6.0 + float2(t * 0.3, -t * 0.2);
        float n = ruidoSuave(p) * 0.55 + ruidoSuave(p * 2.0 + t * 0.2) * 0.3 + ruidoSuave(p * 4.0) * 0.15;
        color = float3(n);
        break;
    }
    case 4: {  // anillos que salen del centro
        float d = length(uv - 0.5) * 10.0 - t;
        float w = fwidth(d);
        color = float3(smoothstep(0.5 - w, 0.5 + w, abs(fract(d) - 0.5) * 2.0));
        break;
    }
    default:  // respiración: blanco que sube y baja cada 4 segundos
        color = float3(0.5 - 0.5 * cos(t * 1.5708));
        break;
    }
    return premultiplicado(color, f, e, forma, muestreo);
}

// MARK: Copiar una textura a otra de distinto tamaño (ver MotorISF.preparar)

struct Copia {
    float4 pos [[position]];
    float2 uv;
};

// Un triángulo que cubre todo.
vertex Copia copiarVertice(uint i [[vertex_id]]) {
    float2 p = float2((i << 1) & 2, i & 2);
    Copia s;
    s.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
    s.uv = float2(p.x, 1.0 - p.y);
    return s;
}

fragment float4 copiarFragmento(Copia f [[stage_in]], texture2d<float> de [[texture(0)]], sampler muestreo [[sampler(0)]]) {
    return de.sample(muestreo, f.uv);
}

// MARK: Transiciones entre escenas

// Mismo orden y tamaño que Mezclador en Motor.swift.
struct Mezclador {
    int tipo;     // en el orden de TipoDeTransicion.allCases: corte, fundido, negro, destello, izquierda, derecha, arriba, abajo
    float k;      // de 0 (solo la de antes) a 1 (solo la nueva)
};

// Las dos escenas ya dibujadas en sus texturas, del tamaño de la salida; aquí solo se juntan.
fragment float4 transicion(Fragmento f [[stage_in]],
                           constant Mezclador &m [[buffer(0)]],
                           texture2d<float> desde [[texture(0)]],
                           texture2d<float> hacia [[texture(1)]],
                           sampler muestreo [[sampler(0)]]) {
    float2 uv = f.uv;
    float k = saturate(m.k);
    float e = k * k * (3.0 - 2.0 * k);
    switch (m.tipo) {
    case 1:  // fundido
        return mix(desde.sample(muestreo, uv), hacia.sample(muestreo, uv), k);
    case 2:  // a negro y de negro
        return k < 0.5 ? desde.sample(muestreo, uv) * (1.0 - 2.0 * k) : hacia.sample(muestreo, uv) * (2.0 * k - 1.0);
    case 3: {  // destello blanco a la mitad
        float4 c = mix(desde.sample(muestreo, uv), hacia.sample(muestreo, uv), smoothstep(0.42, 0.58, k));
        float luz = saturate(1.0 - abs(k - 0.5) * 4.0);
        return float4(mix(c.rgb, float3(1.0), luz), 1.0);
    }
    case 4:  // la nueva entra por la derecha y empuja hacia la izquierda
        return uv.x < 1.0 - e ? desde.sample(muestreo, uv + float2(e, 0.0)) : hacia.sample(muestreo, uv - float2(1.0 - e, 0.0));
    case 5:  // entra por la izquierda y empuja hacia la derecha
        return uv.x < e ? hacia.sample(muestreo, uv + float2(1.0 - e, 0.0)) : desde.sample(muestreo, uv - float2(e, 0.0));
    case 6:  // entra por abajo y empuja hacia arriba
        return uv.y < 1.0 - e ? desde.sample(muestreo, uv + float2(0.0, e)) : hacia.sample(muestreo, uv - float2(0.0, 1.0 - e));
    case 7:  // entra por arriba y empuja hacia abajo
        return uv.y < e ? hacia.sample(muestreo, uv + float2(0.0, 1.0 - e)) : desde.sample(muestreo, uv - float2(0.0, e));
    default:  // corte
        return k < 0.5 ? desde.sample(muestreo, uv) : hacia.sample(muestreo, uv);
    }
}

// La rejilla para enderezar la pared (Straighten the Wall): cuadros y círculos que deben verse cuadrados y redondos.
// La matriz de planoS, planoT y planoW cuenta en cuadros desde el centro del lienzo.
fragment float4 rejillaDePared(Fragmento f [[stage_in]], constant Estilo &e [[buffer(0)]]) {
    float2 q = lugarDelContenido(f, e);
    float2 w = fwidth(q);
    float2 d = abs(fract(q + 0.5) - 0.5) / w;
    float linea = 1.0 - smoothstep(1.0, 2.0, min(d.x, d.y));
    // Un círculo de dos cuadros de radio en el centro, y uno chico en un cuadro de cada cuatro.
    float ancho = max(w.x, w.y);
    float grande = 1.0 - smoothstep(1.5, 3.0, abs(length(q) - 2.0) / ancho);
    float2 celda = floor(q);
    float chico = 1.0 - smoothstep(1.0, 2.0, abs(length(fract(q) - 0.5) - 0.35) / ancho);
    if (fmod(abs(celda.x), 2.0) != 0.0 || fmod(abs(celda.y), 2.0) != 0.0) chico = 0.0;
    float3 color = float3(0.659, 0.827, 0.0) * linea;
    return float4(max(color, float3(max(grande, chico))), 1.0);
}

// Mismo orden y tamaño que PatronDeLuz en Motor.swift.
struct PatronDeLuz {
    int eje;        // 0 columnas, 1 filas, 2 todo blanco, 3 todo negro
    int bit;        // cuál bit del código Gray, 0 el más grueso
    int bits;       // cuántos bits: el lienzo se parte en 2^bits franjas
    int invertido;  // 1: blanco y negro al revés
    float2 lienzo;
};

// Lo que proyecta el AI mapping para saber qué punto del proyector ve la cámara en cada punto de su imagen: franjas
// en código Gray (una franja cambia un solo bit con su vecina, así un error de la cámara cuesta una franja y no más).
fragment float4 patronDeLuz(Fragmento f [[stage_in]], constant PatronDeLuz &p [[buffer(0)]]) {
    if (p.eje >= 2) return float4(float3(p.eje == 2 ? 1.0 : 0.0), 1.0);
    float t = p.eje == 0 ? f.pix.x / p.lienzo.x : f.pix.y / p.lienzo.y;
    int n = 1 << p.bits;
    int franja = clamp(int(floor(t * float(n))), 0, n - 1);
    int gris = franja ^ (franja >> 1);
    int b = (gris >> (p.bits - 1 - p.bit)) & 1;
    if (p.invertido != 0) b = 1 - b;
    return float4(float3(float(b)), 1.0);
}
