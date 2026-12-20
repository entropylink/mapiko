// La silueta fina: Vision da la máscara de la persona en pocos puntos (un dedo mide uno o dos). Un filtro guiado
// (He, Sun y Tang) la pasa al tamaño de la cámara siguiendo las orillas de la imagen: dentro y fuera de la persona
// la máscara no cambia, y en la orilla toma la forma de lo que la cámara ve, al centímetro. Todo lo pesado corre en
// la máscara chica; en grande solo se aplica `a·gris + b`.
#include <metal_stdlib>
using namespace metal;

constant float3 kGris = float3(0.299, 0.587, 0.114);

// En la máscara chica: el gris de la cámara promediado en el área de cada punto (I), la máscara (p), I·p e I·I.
kernel void siluetaJuntar(texture2d<float, access::sample> imagen [[texture(0)]],
                          texture2d<float, access::read> mascara [[texture(1)]],
                          texture2d<float, access::write> salida [[texture(2)]],
                          uint2 g [[thread_position_in_grid]]) {
    if (g.x >= salida.get_width() || g.y >= salida.get_height()) return;
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 tam = float2(salida.get_width(), salida.get_height());
    float2 uv = (float2(g) + 0.5) / tam;
    float2 d = 0.25 / tam;
    float i = 0.25 * (dot(imagen.sample(s, uv + float2(-d.x, -d.y)).rgb, kGris)
                    + dot(imagen.sample(s, uv + float2( d.x, -d.y)).rgb, kGris)
                    + dot(imagen.sample(s, uv + float2(-d.x,  d.y)).rgb, kGris)
                    + dot(imagen.sample(s, uv + float2( d.x,  d.y)).rgb, kGris));
    float p = mascara.read(g).r;
    salida.write(float4(i, p, i * p, i * i), g);
}

// Promedio en una caja de 2·radio+1, en una dirección (se corre dos veces: de lado y de arriba abajo).
kernel void siluetaCaja(texture2d<float, access::read> entrada [[texture(0)]],
                        texture2d<float, access::write> salida [[texture(1)]],
                        constant int2 &paso [[buffer(0)]],
                        constant int &radio [[buffer(1)]],
                        uint2 g [[thread_position_in_grid]]) {
    int2 tam = int2(salida.get_width(), salida.get_height());
    if (int(g.x) >= tam.x || int(g.y) >= tam.y) return;
    float4 suma = 0;
    for (int k = -radio; k <= radio; k++) {
        int2 q = clamp(int2(g) + paso * k, int2(0), tam - 1);
        suma += entrada.read(uint2(q));
    }
    salida.write(suma / float(2 * radio + 1), g);
}

// Con los promedios: a = cov(I, p) / (var(I) + eps), b = media(p) − a·media(I).
kernel void siluetaCoeficientes(texture2d<float, access::read> medias [[texture(0)]],
                                texture2d<float, access::write> salida [[texture(1)]],
                                constant float &eps [[buffer(0)]],
                                uint2 g [[thread_position_in_grid]]) {
    if (g.x >= salida.get_width() || g.y >= salida.get_height()) return;
    float4 m = medias.read(g);
    float varianza = max(m.w - m.x * m.x, 0.0);
    float a = (m.z - m.x * m.y) / (varianza + eps);
    salida.write(float4(a, m.y - a * m.x, 0, 0), g);
}

// En grande: q = a·I + b con a y b promediados y estirados, e I el gris de la cámara en ese punto.
kernel void siluetaAplicar(texture2d<float, access::sample> imagen [[texture(0)]],
                           texture2d<float, access::sample> coeficientes [[texture(1)]],
                           texture2d<float, access::write> salida [[texture(2)]],
                           uint2 g [[thread_position_in_grid]]) {
    if (g.x >= salida.get_width() || g.y >= salida.get_height()) return;
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 uv = (float2(g) + 0.5) / float2(salida.get_width(), salida.get_height());
    float2 ab = coeficientes.sample(s, uv).xy;
    float i = dot(imagen.sample(s, uv).rgb, kGris);
    salida.write(float4(saturate(ab.x * i + ab.y)), g);
}
