# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

El dueño de Entropy, una sola persona que monta y opera sus propios shows de projection mapping: festivales, eventos y trabajos de videojuegos. Por ahora la app es de uso propio y no se distribuye.

Hace las dos tareas por igual:
- **Montaje:** colocar superficies sobre objetos reales, afinar esquinas, poner contenidos.
- **Función en vivo:** lanzar cues, timeline, MIDI, tempo y osciladores.

El iPad a veces va en la mano, caminando por el lugar, y a veces queda fijo en horizontal sobre una mesa o un soporte. La luz depende del lugar, y la función casi siempre es a oscuras.

## Product Purpose

Mapiko hace projection mapping desde un iPad Air 5 (M1, iPadOS 26) conectado por USB-C/HDMI a un proyector Epson Home Cinema 8350 (1920×1080). La meta es igualar lo que hace MadMapper 6.2 sin computadora. Funciona si se puede montar y operar un show completo solo con el iPad, sin trabarse, y si cualquier función se encuentra al momento.

## Positioning

Todo el mapeo y el show caben en un iPad. Además abre sin editarlos los shaders ISF y los Materials de MadMapper, y reacciona a MIDI y al audio.

## Operating Context

- **Montaje:** el editor muestra el cuadro del proyector con el contenido ya dibujado. Encima van los contornos y los puntos que se arrastran: esquinas, malla y máscaras. Hay lupa al arrastrar y flechas para afinar de pixel en pixel.
- **Función:** modo show bloqueado con GO, atrás, apagón, congelar y lista de cues; la opacidad de cada superficie, la timeline con marcadores y el tempo con tap. Los controles se asignan a MIDI con "Aprender MIDI" (controlador M-Audio Oxygen Pro Mini).
- **Entradas:** dedo, Apple Pencil, mouse, teclado o trackpad, y un controlador MIDI. Todas tienen que servir.
- **Archivos:** el show es un paquete `.mapiko` en Archivos. Lleva versiones, bitácora diaria y medios importados de Archivos o de Fotos.

## Capabilities and Constraints

- **Superficies:** cuadro, triángulo, círculo, línea y máscara. Cada una tiene malla de ajuste, borde difuminado, grupo, candado, ojo, orden, duplicar y borrar.
- **Contenidos:** rejilla de alineación, blanco, generadores, imagen, video, shaders ISF o Materials de MadMapper con sus controles, efectos encima, recorte de entrada, opacidad y mezcla.
- **Show:** cues con fundido y avance solo, timelines con keyframes, marcadores y pistas de audio, tempo con tap o reloj MIDI, osciladores, MIDI aprendible para casi todo y entrada de audio.
- **Diagnóstico:** foto de fondo para trazar, medidor de cuadros, datos de la salida y del iPad, temperatura y bitácora.
- **Restricciones técnicas:**
  - SwiftUI en Swift 6 y Metal.
  - Sin Mac: compila GitHub Actions y se instala con Sideloadly, con una firma que dura 7 días.
  - No hay simulador local para ver la interfaz; se prueba en el iPad real.

## Brand Commitments

Nombre "Mapiko", de Entropy. La interfaz va en español de México, con frases claras y verbos directos.

## Product Principles

- **Nada escondido.** Toda función que existe hoy se encuentra rápido; reorganizar nunca es quitar.
- **Lo más fácil de usar del universo.** Quien llega en frío entiende qué tocar sin leer instrucciones.
- **No ilumina el lugar.** Durante la función, la pantalla del iPad no debe brillar ni distraer en la oscuridad.
- **Ni lista genérica de Ajustes, ni consola densa tipo MadMapper.**
- **Sirve igual con dedo, Pencil, mouse, teclado y MIDI.**

## Accessibility & Inclusion

Los objetivos táctiles deben ser grandes para usarlos en la mano, de pie y a oscuras. La lectura tiene que funcionar con poca luz y sin deslumbrar.
