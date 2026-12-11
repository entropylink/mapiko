# Prototipo web del editor (Fase 1)

Sirve para decidir cómo se siente el editor con los dedos antes de escribirlo en Swift. Es desechable: lo que se conserva son las decisiones de diseño y `geometria.js`, que se porta a `MapikoCore`.

## Abrirlo

En la computadora, dentro de esta carpeta:

```bash
node servidor.mjs
```

La consola muestra dos direcciones:

- En la computadora: `http://localhost:8090`
- En el iPad, conectado a la misma red Wi-Fi: `http://<IP de la computadora>:8090`

Si el iPad no abre la página, Windows probablemente está bloqueando el puerto: acepta el aviso del Firewall para Node en redes privadas.

En Safari del iPad, Compartir > Agregar a pantalla de inicio la abre a pantalla completa, sin barras de Safari.

## Usarlo con el proyector

- **Desde la computadora:** "Abrir ventana de salida", arrastra esa ventana al proyector y tócala para pantalla completa. Lo que mueves en el editor se mueve en vivo en la salida.
- **Desde el iPad por cable:** el iPad duplica su pantalla al proyector. Mapea con la imagen en la pared y luego toca "Ver solo la salida" para esconder las asas y el panel; toca dos veces para volver. Por estar duplicada, la imagen no ocupa todo el proyector: es una limitación de la web en iPad que la app nativa no tendrá.

## Qué hace

- Cuadros, triángulos y círculos con su patrón de color, nombre y "arriba".
- Perspectiva real al mover esquinas, y malla de 3×3 a 8×8 encima de la perspectiva.
- Esquinas que se sueldan con las de otra superficie y luego se mueven juntas.
- Lupa al arrastrar un punto, empuje de 1 y 10 pixeles del proyector, y teclado (flechas, Mayús, Tab para cambiar de esquina, Ctrl+Z).
- Lista de superficies: ocultar, bloquear, orden, duplicar, renombrar, borrar.
- Foto de fondo para trazar encima (solo se ve en el editor), patrón de prueba con borde de 1 px.
- Contenido: patrón, blanco, una imagen o video del iPad, o un shader.
- Shaders ISF (`.fs`, el formato de isf.video): "✨ Shader…" carga uno o varios archivos tal cual, con su `.vs` y las imágenes de `IMPORTED` si las eliges juntas. Sus entradas aparecen como controles (deslizadores, colores, casillas, listas, puntos, botones de evento e imágenes). Soporta varios pases, buffers persistentes y de punto flotante, y tamaños de pase como `$WIDTH/2.0`. Si un shader no compila, el error dice el archivo y la línea originales. Los shaders cargados se guardan en el navegador.
- Materials de MadMapper (la carpeta de un Material: elige todos sus archivos juntos). Se leen sin modificarlos:
  - `materialColorForPixel` en lugar de `main`, con su `.vs` (`materialVsFunc`) si lo trae.
  - Generadores (`GENERATORS`): `time_base`, `animator`, `shaper`, `damper`, `adsr`, `linear_filter`, `ease_filter`, `multiplier`, `incrementer` y `pass_thru` con el BPM (fijo en 120 por ahora).
  - Tipos `int`, `floatRange`, `curve` y los `long` con etiquetas de texto.
  - Banderas `generate_as_define` (cambiar el valor recompila el shader), `trigger` y `hidden`.
  - `#include` de `MadCommon`, `MadNoise` y `MadSDF`, que vienen en `shaders/madmapper/` con su licencia BSD. Los `.glsl` propios del Material se eligen junto con el `.fs`.
  - `mm_LastFrame` (el cuadro anterior), `CLOCK_TIME`, `IMG_NORM_PIXEL_LOD`, `IMG_TEXEL_FETCH` y los filtros y repeticiones de `IMPORTED`.
  - Encabezados con comas de más o de menos, comentarios, `"Label"` en minúsculas y otros descuidos que MadMapper acepta.
- Surface FX de MadMapper (`fxColorForPixel`): aparecen con una entrada "Medio de entrada" para elegir qué imagen o video procesan.
- Con los 638 Materials de video del repositorio público de MadMapper (abril de 2025), en Chrome de escritorio compilan y dibujan 586. Para lograrlo, el prototipo repara solo las líneas que WebGL rechaza (ver `reparar.js`); el GLSL de escritorio de MadMapper es más permisivo que el de WebGL.
- Cuatro shaders de ejemplo en `shaders/`: ondas, rayas, eco (varios pases con memoria) y caleidoscopio (entrada de imagen).
- Deshacer, guardado automático en el navegador, exportar e importar `mapeo.json`.

## Qué no hace todavía

- Los videos e imágenes no se guardan: al recargar hay que volver a elegirlos.
- Las entradas de audio de los shaders reciben silencio: el micrófono pide HTTPS en el iPad y llega con la app nativa.
- De los 52 Materials que no entran:
  - 20 mezclan enteros y decimales de formas que la reparación no adivina.
  - 14 llaman funciones con tipos que no cuadran.
  - 4 usan texturas cúbicas.
  - Los 14 restantes tienen errores propios del archivo, extensiones de GLSL, arreglos de tamaño variable o un encabezado que vive en el .vs.

  La app nativa no repara nada: compila el GLSL de escritorio tal cual (glslang y SPIRV-Cross a Metal).
- Los Materials de láser (`laserMaterialFunc`) se rechazan con un aviso: dibujan trazos para un láser y el prototipo no tiene salida de láser.
- Las curvas (`curve`) usan la del archivo; todavía no hay editor de curvas.
- El primer Material que usa MadNoise tarda unos segundos en compilar; los siguientes reusan la librería ya reparada.
- Máscaras bezier, recorte de entrada, zoom de la vista y cues: son de las fases siguientes.
- La foto de fondo se recorta al cuadro del proyector; no se alinea con marcadores.

## La prueba de esta fase

Con los dedos en el iPad, sobre una foto de una escena real, mapear tres superficies en menos de 5 minutos. Anota lo que estorbe: eso es lo que vale de este prototipo.

## Pruebas de las matemáticas

```bash
node --test pruebas.mjs pruebas-isf.mjs
```
