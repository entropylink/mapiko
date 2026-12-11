# Mapiko (paquete Swift)

Nada de aquí usa Apple, así que todo compila y se prueba en Windows:

- `MapikoCore`: las matemáticas del mapeo (portadas de `prototipo/geometria.js`), el mapeo con sus superficies, y el análisis de los shaders ISF y de MadMapper con sus generadores (portados de `prototipo/isf.js` y `prototipo/generadores.js`). Swift puro.
- `MapikoShaders`: lleva el GLSL de un shader a Metal. glslang lo compila a SPIR-V y SPIRV-Cross lo traduce a MSL para iOS.
- `Glslang` y `SpirvCross`: el código de esas dos librerías de Khronos, copiado tal cual (ver el `LEEME.md` de cada una).

## Correr las pruebas en Windows

Necesita Swift 6.4.3 para Windows (instalado con `winget install --id Swift.Toolchain -e`) y Visual Studio con las herramientas de C++.

En una terminal nueva, dentro de esta carpeta:

```bash
swift test
```

`MapikoCore` tiene 84 pruebas:

- las 12 de `prototipo/pruebas.mjs`;
- 7 de la malla que dibuja la GPU (`DibujoTests.swift`), entre ellas una que simula cómo interpola la GPU y comprueba que la perspectiva sale exacta;
- 9 del mapeo con varias superficies (`MapeoTests.swift`): qué toca el dedo, esquinas soldadas, imán, malla, candado, escalar, deshacer y guardado.
- 6 de la segunda mitad del editor (`FormasYGruposTests.swift`): la línea, la curva de las máscaras y sus puntos, los grupos, el recorte de entrada y que un proyecto guardado antes se siga abriendo.
- 4 de la Fase 4 (`MediosYMezclaTests.swift`): qué videos avisan y cuáles se arreglan convirtiéndolos, y que la opacidad, la mezcla, los generadores y los shaders se guarden sin romper los proyectos viejos.
- 19 de los shaders (`ISFTests.swift`): las de `prototipo/pruebas-isf.mjs` (encabezado, JSON tolerante, macros, includes, defines, Materials, Surface FX, tamaños de pase, curvas y generadores), cambiadas donde Mapiko genera GLSL 4.50, más archivos con fin de línea de Windows y qué shaders son efectos.
- 9 del show (`ShowTests.swift`): la de recalibrar (se mueven las esquinas después de guardar los cues y todos siguen con la geometría nueva), la lista de cues, el guardado, los fundidos (con el mismo contenido se interpola; con otro, las dos opacidades dan el fundido exacto), y el MIDI (paquetes UMP, botones que se disparan solo al apretar, asignaciones que reemplazan a las viejas).
- 5 del audio (`AudioTests.swift`): el espectro de una senoidal tiene su pico en su banda, el volumen y la ganancia, la onda, la envolvente ATTACK/DECAY/RELEASE de MadMapper y cómo se leen las entradas de audio del encabezado.
- 7 de la timeline (`TimelineTests.swift`):
  - las cuatro interpolaciones de MadMapper (corte, lineal, bezier con asas y curva automática);
  - poner y mover keyframes;
  - los marcadores de pausa, bucle e ir a;
  - que la timeline pone los cues con el mismo fundido que la lista de cues y las pistas encima, sin tocar la geometría;
  - el guardado;
  - las pistas de audio: en qué segundo del archivo va cada segundo de la timeline;
  - la forma de onda.
- 3 del MIDI de la Fase 8 (`MidiTests.swift`): asignaciones que valen solo para un controlador, una perilla que mueve una entrada de shader dentro de su mínimo y su máximo (float, int, long, bool, punto y color), y que las asignaciones viejas se sigan abriendo.
- 4 del tempo y los osciladores de la Fase 8 (`ModulosTests.swift`): las cinco formas de onda con su fase y su rango, el tap tempo, el tempo del reloj MIDI, y que todo se guarde con el show.

`MapikoShaders` tiene 6 más, que compilan de punta a punta hasta MSL: un fragmento suelto, un error con su registro, los cuatro shaders de ejemplo, un Material con las tres librerías de MadMapper, su `.vs` y el cuadro anterior, un Surface FX, y un error dentro de una librería que dice el archivo y la línea.

### Los Materials de MadMapper

La prueba `materialesDeMadMapper` solo corre si `MAPIKO_MATERIALES` apunta a una copia del repositorio público [MadMapper-Materials](https://github.com/madmappersoftware/MadMapper-Materials). Traduce los 638 Materials de video y falla si llegan a Metal menos del 95 %:

```bash
git clone --depth 1 https://github.com/madmappersoftware/MadMapper-Materials.git ../materiales
MAPIKO_MATERIALES=../materiales MAPIKO_REPORTE=reporte.txt swift test --filter materialesDeMadMapper
```

En Windows llegan 620 de 638 (97.2 %). De los 18 que no:

- 4 usan texturas cúbicas;
- 3 truenan en SPIRV-Cross;
- el resto trae errores en su propio código: funciones repetidas, una constante que no existe, un Material sin encabezado.

En GitHub, `.github/workflows/materiales.yml` hace lo mismo en un Mac y además compila cada MSL con el compilador de Metal de Apple.

El aviso `unable to create symbolic link` es inofensivo: Windows no deja crear el enlace `.build/debug` sin el Modo de desarrollador. Si molesta, se quita activándolo en Configuración > Privacidad y seguridad > Para programadores.

## Lo que sigue

Lo que depende de Metal, AVFoundation y CoreMIDI vive en la app (`../App`) y se compila en la nube, no en Windows. La app usa `MapikoCore` y `MapikoShaders`.
