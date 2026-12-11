# Mapiko (paquete Swift)

Por ahora solo trae `MapikoCore`: las matemáticas del mapeo, portadas de `prototipo/geometria.js`, en Swift puro sin nada de Apple. Por eso compila y se prueba en Windows.

## Correr las pruebas en Windows

Necesita Swift 6.4.3 para Windows (instalado con `winget install --id Swift.Toolchain -e`) y Visual Studio con las herramientas de C++.

En una terminal nueva, dentro de esta carpeta:

```bash
swift test
```

Son 37 pruebas:

- las 12 de `prototipo/pruebas.mjs`;
- 7 de la malla que dibuja la GPU (`DibujoTests.swift`), entre ellas una que simula cómo interpola la GPU y comprueba que la perspectiva sale exacta;
- 9 del mapeo con varias superficies (`MapeoTests.swift`): qué toca el dedo, esquinas soldadas, imán, malla, candado, escalar, deshacer y guardado.
- 6 de la segunda mitad del editor (`FormasYGruposTests.swift`): la línea, la curva de las máscaras y sus puntos, los grupos, el recorte de entrada y que un proyecto guardado antes se siga abriendo.
- 3 de la Fase 4 (`MediosYMezclaTests.swift`): qué videos avisan y cuáles se arreglan convirtiéndolos, y que la opacidad, la mezcla y los generadores se guarden sin romper los proyectos viejos.

El aviso `unable to create symbolic link` es inofensivo: Windows no deja crear el enlace `.build/debug` sin el Modo de desarrollador. Si molesta, se quita activándolo en Configuración > Privacidad y seguridad > Para programadores.

## Lo que sigue

Los módulos `MapikoRender`, `MapikoMedia`, `MapikoIO` y `MapikoApp` dependen de Metal, AVFoundation y CoreMIDI, así que esos se compilan en la nube, no en Windows. La app de prueba del iPad vive en `../App` y ya usa `MapikoCore`.
