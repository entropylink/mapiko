# Plan Mapiko iPad

Plan de construcción de Mapiko como app de mapping autónoma para iPad. Fecha: 16 de noviembre de 2026. Actualizado el 24 de noviembre con tu iPad y tu proyector confirmados, y el 10 de diciembre con la meta de tener todas las funciones de MadMapper 6.2 (ver "Paridad con MadMapper 6.2").

Se apoya en el informe [App de mapping para iPad](reports/App%20de%20mapping%20para%20iPad.md). El plan de octubre ([Plan Mapiko.html](Plan%20Mapiko.html)) describe el sistema grande: nodos de escritorio, LED, DMX y calibración con IA. Este plan no lo borra: construye primero la pieza que ese plan llamaba "nodo ligero" y la convierte en el producto.

## Qué se construye

Una app para tu iPad Air de 5.ª generación (MM9E3LL/A: modelo A2588, M1, 8 GB, 64 GB, solo Wi-Fi) que mapea sobre tu Epson Home Cinema 8350 conectado por cable a 1080p y 60 fps, sin computadora durante el show. El iPad es el editor y el motor a la vez: su pantalla es el control y el proyector recibe una imagen limpia.

**Fácil como Lazy Lighting** significa: de abrir la app a una superficie mapeada en menos de cinco minutos, sin leer nada.

**Profesional como MadMapper** significa: lista de superficies, warp por esquinas y por malla, máscaras, cues con fundidos, MIDI, y un guardado que nunca pierde nada.

### Cómo sabremos que "funciona perfectamente"

Son las pruebas que la versión 1 debe pasar en tu iPad con tu proyector. Ninguna es opinión.

| Prueba | Criterio |
|---|---|
| Resistencia | 8 horas de salida a 1080p60 con 4 videos HEVC de 1080p, conectado a corriente, sin un solo cuadro perdido |
| Salida limpia | Borde de 1 pixel visible completo en el proyector; nunca aparece interfaz en la proyección |
| Desconexión | Se desconecta y reconecta el hub 20 veces seguidas: la app no truena y la imagen vuelve sola en menos de 3 segundos |
| Pérdida de datos | Se mata la app 50 veces en momentos al azar durante la edición: el proyecto abre siempre y se pierde como máximo el último gesto |
| Recalibrar | Se mueve el proyector, se reajustan las esquinas una vez y todos los cues quedan alineados sin tocarlos |
| Primer uso | Tres personas que no conocen la app mapean una caja en menos de 5 minutos sin ayuda |
| Reanudar | Se apaga y enciende el iPad: al abrir la app, el último show está en el proyector en menos de 10 segundos |
| Calor | En la prueba de resistencia el iPad no llega al estado térmico "serio"; si llega, la app baja carga antes de perder cuadros |

## Supuestos

Los digo para que los corrijas si alguno está mal.

1. **El destino es el iPad.** La Y700 no corre esta app: una app nativa de iPad no existe en Windows. La Y700 queda como plan B con software existente (ver "Plan B" abajo).
2. **Se desarrolla en tu equipo de escritorio** (i5-11600K, RTX 3060 Ti, 32 GB, Windows 10), que es donde corre Claude Code. La investigación asumió por error mío que desarrollarías en la Y700; las conclusiones no cambian.
3. **No tienes Mac** y arrancamos sin ella. Es una decisión que se revisa al final de la Fase 2.
4. **Un solo proyector, por cable.** AirPlay queda como comodidad, no para shows.
5. **Es para ti, no para distribuir.** La versión 1 la usas y la pruebas tú en tus propios trabajos. Precio, tienda y beta con otras personas quedan para cuando decidas distribuirla, si lo decides.
6. **El proyector es un Epson Home Cinema 8350.** Es 1080p nativo (1920×1080, 3LCD), con 2,000 lúmenes, dos entradas HDMI 1.3 que aceptan 1080p a 60 Hz y desplazamiento de lente manual. Queda descartado el riesgo de que el iPad solo le mande espejo por baja resolución. Para mapear, la imagen se acomoda con el desplazamiento de lente y la corrección trapezoidal del proyector se deja en cero: así llegan a la pared los 1920×1080 pixeles y el warp lo hace la app. Es un proyector de lámpara de 2010; si la lámpara tiene muchas horas, da menos luz.
7. **Después del iPad sigue Windows.** Ver "Lo siguiente: Windows" abajo. Mac, Android y iPhone no están en el plan.
8. **El iPad tiene iPadOS 26.6.2 y se queda así durante la Fase 0.** La app se compila con el SDK de iOS 26 que trae el Mac de GitHub. iPadOS 27 rompió la salida al proyector de varias apps y cambia la forma de pedir la pantalla externa; cuando actualices, la app agrega la forma nueva.
9. **Sin pagar a Apple por ahora.** La app se instala con un Apple ID gratis y Sideloadly, y la firma dura 7 días.

## Decisiones que son tuyas

| Decisión | Mi recomendación | Cuándo se necesita |
|---|---|---|
| Pagar el Apple Developer Program (US$99 al año) | Por ahora no. Se arranca con un Apple ID gratis y Sideloadly: la app caduca cada 7 días y hay que volver a firmarla. Conviene pagar antes del primer evento que importe; con la cuenta de pago dura hasta un año instalada directo, o 90 días por TestFlight | Antes del primer evento con la app |
| Comprar una Mac mini M1 usada (unos MXN 6,000 a 10,000) | Esperar a la Fase 2. Si para entonces el ciclo de 10 a 25 minutos por prueba frena el trabajo, es la mejor compra del proyecto | Fin de la Fase 2 |
| A quién se le vende | A quien hace trabajos pequeños pagados. Es un público chico pero es el que pide lo que quieres construir | Solo si decides distribuirla |
| Modelo de cobro | Pago único con prueba gratis real y sin marca de agua sobre la proyección. La suscripción es la queja número uno de la categoría | Solo si decides distribuirla |
| Repositorio público o privado | Privado. Alcanza con los minutos gratis de GitHub más los de Codemagic | Fase 0 |
| DMX, Art-Net y NDI | Fuera de la versión 1; entran en las fases 8 a 10. Ninguna reseña móvil los pide, y Art-Net y NDI piden permiso de red local en iPadOS (NDI además pide aceptar su licencia) | Después de la versión 1 |

## Compras

| Qué | Para qué | Costo |
|---|---|---|
| Apple Developer Program (después) | Firma de un año, TestFlight y publicar. Por ahora se usa un Apple ID gratis | US$99 al año |
| Hub USB-C con HDMI y entrada de corriente | Sacar video y cargar al mismo tiempo. El adaptador A2119 de Apple es la referencia | Por cotizar |
| SSD externo USB-C | Los 64 GB del iPad alcanzan para pocas horas de video | Por cotizar |
| Controlador MIDI USB (opcional) | Probar MIDI Learn en la Fase 5 | Por cotizar |
| Mac mini M1 usada (opcional) | Depurador, medición de GPU e instalación al instante | MXN 6,000 a 10,000 en anuncios |

## Principios del producto

Cada uno viene de una queja o de una fortaleza documentada en el informe.

1. **El lienzo es el cuadro del proyector.** Lo que mueves en el iPad se mueve en la pared.
2. **Primero la salida.** El contenido llena cada superficie por defecto. El recorte de entrada aparece solo si lo pides.
3. **El mapeo vive aparte de los cues.** Recalibrar no rompe el show. Es la queja más seria contra MadMapper.
4. **La proyección nunca muestra interfaz** y la app dice a qué resolución real está saliendo.
5. **Se puede probar con tu proyector antes de pagar**, y hay modo sin proyector.
6. **Nunca se pierde trabajo.** Autoguardado que no pisa lo guardado, versiones para volver atrás y un paquete de show con todos los medios.
7. **Modo show.** Geometría bloqueada, toques accidentales ignorados, apagón y congelado al instante. MadMapper no lo tiene.
8. **La app se cuida sola.** Revisa los medios antes del show, vigila el calor y reanuda el último show al abrir.
9. **Precisión para dedos.** Lupa, empuje de 1 y 10 pixeles, teclado, interfaz horizontal y en español.

## Arquitectura

**Lenguaje y motor:** Swift, SwiftUI para el editor, Metal para dibujar, AVFoundation para video, CoreMIDI para MIDI. Es el único camino donde la salida al proyector, el video por hardware y el MIDI son funciones directas del sistema.

**Estructura:** un paquete SwiftPM con cinco módulos. Esa forma la compilan Xcode en la nube, Swift Playground en el iPad y, si se compra, la Mac.

| Módulo | Qué contiene | Dónde se prueba |
|---|---|---|
| `MapikoCore` | Modelo del proyecto, matemáticas del warp (homografía, malla), motor de cues, guardado. Swift puro, sin nada de Apple | En Windows, con pruebas automáticas |
| `MapikoRender` | Dibujo con Metal: superficies, máscaras, mezcla, patrón de prueba | En el iPad |
| `MapikoMedia` | Decodificación de video e imágenes, revisión previa de medios | En el iPad |
| `MapikoIO` | MIDI, análisis de audio, detección de pantalla externa | En el iPad |
| `MapikoApp` | Editor en SwiftUI, escena del proyector, modo show | En el iPad |

Poner toda la lógica posible en `MapikoCore` es lo que hace llevadero trabajar sin Mac: esa parte se compila y se prueba aquí en segundos, y solo lo que toca pantalla necesita el viaje al iPad.

**Dos pantallas, un motor.** El editor del iPad y la escena del proyector comparten las mismas texturas. El proyector se dibuja al ritmo de su propia pantalla; el editor muestra una vista previa de lo mismo.

**Formato del proyecto:** una carpeta `.mapiko` con tres partes separadas.

- `mapeo.json`: superficies y su geometría. Los cues no pueden escribir aquí.
- `show.json`: cues, fundidos, asignaciones MIDI.
- `medios/`: copias de los archivos, o referencias a los que viven en el SSD externo.

Cada guardado escribe un archivo nuevo y luego lo intercambia, de modo que un cierre a medias nunca deja un proyecto roto. Se conservan las últimas versiones.

**Códecs:** H.264 y HEVC. ProRes no, porque este iPad no lo decodifica por hardware. HAP solo entra si la Fase 0 confirma que tu iPad lo soporta.

## Cómo se trabaja sin Mac

1. El código vive en un repositorio privado de GitHub. Claude Code lo escribe en tu equipo de escritorio.
2. `MapikoCore` se compila y prueba en Windows con el compilador de Swift para Windows. Por verificar en la Fase 0.
3. Al subir cambios, una Mac rentada por minutos en GitHub Actions compila la app y deja un `.ipa` sin firmar. En Windows, Sideloadly lo firma con el Apple ID gratis y lo instala por cable. Son unos 6 minutos de compilación más uno o dos para instalar. Cuando se pague la cuenta de Apple, la misma compilación firma y manda a TestFlight. Los pasos están en `App/LEEME.md`.
4. Los minutos gratis de un repositorio privado dan unas 32 compilaciones al mes. Codemagic suma 500 minutos gratis. Pasando de eso cuesta US$0.062 por minuto.
5. Los errores del iPad se leen desde Windows por cable con `pymobiledevice3`. No hay depurador paso a paso.
6. La app lleva desde el primer día un medidor en pantalla (cuadros por segundo, tiempo por cuadro, cuadros perdidos, temperatura, memoria) y un registro de eventos que se puede exportar.

Para no gastar compilaciones: se agrupan cambios, y todo lo que se puede probar en Windows se prueba en Windows.

## Fases

Las semanas son estimaciones mías de trabajo enfocado, sin Mac. No tienen fuente y se corrigen al terminar la Fase 0, cuando se conozca el tiempo real del ciclo.

### Fase 0. Tubería y pruebas de riesgo (1 a 2 semanas)

Contesta si el plan se sostiene antes de construir nada.

**Tareas**

- Crear un Apple ID gratis solo para firmar, e instalar en Windows iTunes e iCloud (de la página de Apple) y Sideloadly. Lo haces tú.
- ~~Confirmar el modelo.~~ Hecho: MM9E3LL/A es la A2588 de 64 GB solo Wi-Fi.
- Crear el repositorio privado y el paquete SwiftPM.
- Armar la compilación en la nube de un `.ipa` sin firmar. Escrita el 24 de noviembre en `.github/workflows/ipa.yml`; falta su primera corrida.
- App mínima: un patrón de prueba en la pantalla externa y, en el iPad, lo que el sistema dice de esa salida. Escrita en `App/`; falta compilarla. El triángulo de Metal y el medidor de cuadros van en la siguiente versión.
- ~~Instalar el compilador de Swift en Windows y correr una prueba de `MapikoCore`.~~ Hecho el 24 de noviembre: Swift 6.4.3 compila `MapikoCore` en Windows y pasan las 12 pruebas del warp (ver `Mapiko/LEEME.md`).
- Leer los registros del iPad desde Windows.

**Las cuatro pruebas en tu iPad**

| Prueba | Qué decide |
|---|---|
| Consultar si el iPad soporta texturas BC | Si HAP entra alguna vez |
| Conectar tu proyector, listar las resoluciones que ofrece y dibujar un borde de 1 pixel | Si la salida llega a 1920×1080 exactos |
| Reproducir N videos HEVC de 1080p durante 30 minutos, con corriente y con batería | El número real de capas |
| Bloquear el iPad y cambiar de app durante la salida | Qué ve el público cuando algo sale mal |

**Criterio de salida:** un cambio hecho en Windows llega al iPad y se ve en el proyector, con el tiempo del ciclo medido. Las cuatro pruebas tienen resultado escrito en `pruebas/fase-0.md`.

**Si algo falla:** si la salida no llega a 1080p limpia con tu proyector, se prueba con otro proyector o monitor antes de seguir. Si el ciclo pasa de 30 minutos o la firma desde Windows no funciona, se adelanta la decisión de la Mac. Si el iPad no sostiene 4 videos, el piso baja y el diseño se ajusta a lo medido.

### Fase 1. Prototipo web del editor (1 semana, en paralelo con la Fase 0)

Se puede empezar hoy porque no depende de Apple.

Una página HTML que corre en Chrome en tu equipo y en Safari en el iPad, para decidir cómo se siente el editor antes de escribirlo en Swift: arrastrar esquinas, soldar esquinas cercanas, malla, lupa, empuje fino, lista de superficies. Es desechable: se queda el diseño y las matemáticas, no el código.

**Criterio de salida:** con los dedos en el iPad se mapean tres superficies sobre una foto de una escena real en menos de 5 minutos, y las fórmulas del warp quedan escritas como pruebas para `MapikoCore`.

### Fase 2. Motor de salida (2 a 3 semanas)

**Estado (11 de diciembre de 2026):** escrita, falta compilarla en la nube y probarla en el iPad. Ya hay escena del proyector con dibujo en Metal al ritmo de la pantalla externa, una superficie con perspectiva exacta, contenido de rejilla, blanco, imagen o video en bucle, editor de esquinas con flechas de 1 y 10 pixeles, medidor de cuadros perdidos y guardado en `mapeo.json`. Las instrucciones de la prueba están en `App/LEEME.md`.

- Escena del proyector según las reglas de iPadOS 26 (y de iPadOS 27 cuando actualices), con detección de conexión y desconexión.
- Ciclo de dibujo a 60 fps atado a la pantalla externa.
- Una superficie con warp por esquinas y perspectiva correcta.
- Una capa de imagen y una de video en bucle.
- Patrón de prueba con borde de 1 pixel, rejilla y resolución real.
- Conducta definida al desconectar: la app sigue, avisa en el iPad y retoma sola.
- Reposo automático desactivado mientras hay salida.

**Criterio de salida:** un video mapeado sobre una caja real, 30 minutos a 60 fps sin cuadros perdidos, y 20 desconexiones seguidas sin tronar.

**Punto de decisión:** la Mac mini. Con dos fases de experiencia ya se sabe cuánto cuesta el ciclo en la nube.

### Fase 3. Editor de mapeo (3 a 4 semanas)

**Estado (11 de diciembre de 2026):** escrita completa, sin probar en el iPad. Tiene:

- varias superficies con lista: nombre, orden, ocultar, candado, duplicar y borrar;
- cuadro, triángulo y círculo, con borde difuminado;
- malla de ajuste de 3×3 a 8×8;
- esquinas que se sueldan y se pegan;
- flechas y teclado para empujar 1 o 10 pixeles;
- deshacer y rehacer;
- la vista previa del contenido en el iPad, que sirve para mapear sin proyector;
- lupa al arrastrar un punto;
- línea con grosor;
- máscaras con curva bezier, picos, borde difuminado y modo invertido;
- grupos que se mueven juntos;
- recorte de entrada;
- foto de fondo para trazar encima;
- la carpeta `Proyecto.mapiko` con autoguardado, visible en la app Archivos.

Las reglas del editor viven en `MapikoCore` (`Mapeo.swift` y `Geometria.swift`), con pruebas en Windows.

Las curvas de las máscaras pasan por sus puntos con asas automáticas (Catmull-Rom convertido a bezier), en vez de asas que se arrastran a mano: con el dedo es más rápido. Si hace falta, las asas manuales se agregan después.

Falta la prueba de salida: tres personas, una caja y 5 minutos, y matar la app 50 veces.

La parte "fácil como Lazy Lighting".

- Lista de superficies: nombre, orden, ocultar, candado, grupo, duplicar.
- Formas: cuadrilátero, triángulo, círculo y línea.
- Warp por esquinas y por malla con subdivisiones ajustables.
- Máscaras con curvas bezier y borde difuminado.
- Precisión: lupa, empuje de 1 y 10 pixeles, esquinas que se sueldan, teclado.
- Deshacer y rehacer.
- Modo sin proyector.
- Recorte de entrada opcional, para repartir un video entre varias superficies.
- Foto de fondo tomada desde la posición del proyector, para trazar sobre ella.
- Proyecto `.mapiko` con autoguardado desde el primer día.

**Criterio de salida:** la prueba de primer uso (tres personas, una caja, 5 minutos) y la prueba de matar la app 50 veces.

### Fase 4. Medios y contenido (4 a 6 semanas)

**Estado (11 de diciembre de 2026):** la primera mitad está escrita, sin probar en el iPad. Tiene:

- importar desde Archivos (con el SSD) y desde Fotos;
- revisión de videos al importarlos, con conversión a HEVC en el iPad;
- opacidad y cuatro mezclas por superficie: normal, suma, pantalla y multiplicar;
- seis generadores propios escritos en Metal;
- el paquete de show: `Proyecto.mapiko` es un tipo de archivo de la app, se guarda en el SSD y se abre en otro iPad;
- versiones del mapeo.

La regla de qué videos avisan está en `MapikoCore/RevisionDeVideo.swift`, con pruebas.

La conversión del iPad no baja los cuadros por segundo; un video de más de 60 se convierte en la computadora.

La segunda mitad también está escrita. Le falta probarla en el iPad.

- **Shaders:** ISF, Materials y Surface FX de MadMapper, compilados en el iPad.
  - El análisis está en `MapikoCore/ISF.swift` y `MapikoCore/GeneradoresISF.swift`; el paso a Metal, en `MapikoShaders`.
  - Todo eso se prueba en Windows.
  - Cada shader se dibuja en su propia textura, con sus pases, el cuadro anterior y sus generadores. Lleva controles para cada entrada.
- **Biblioteca:** 4 ejemplos propios y los 42 Materials de fábrica de MadMapper (Apache 2.0), con las librerías MadCommon, MadNoise y MadSDF.
- **Materials:** en Windows, 620 de los 638 Materials de video llegan a MSL (97.2 %). GitHub vuelve a medirlo en un Mac en cada cambio del paquete, ya con el compilador de Metal.

Faltan las pruebas en el iPad: 30 minutos con varias capas, y el paquete después de reinstalar. Las entradas de imagen y de audio de los shaders llegan en negro hasta la Fase 5.

Lo que trae la fase completa:


- Importar desde Archivos, Fotos y SSD externo.
- Revisión previa: avisa si un video tiene un códec o tamaño que el iPad no reproduce con soltura y ofrece convertirlo.
- Varias capas con opacidad y modos de mezcla.
- Biblioteca inicial de generadores (shaders) para tener contenido sin importar nada. Los shaders ISF de Vidvox tienen licencia permisiva y sirven de base.
- Shaders de MadMapper tal cual, sin editarlos: archivos ISF (con varios pases), Materials y Surface FX. El análisis del encabezado, los generadores, los includes y los defines ya están escritos y probados en el prototipo (`prototipo/isf.js` y `prototipo/generadores.js`) y se portan a `MapikoCore`. El GLSL de escritorio se compila en el iPad con glslang y SPIRV-Cross a Metal; los dos tienen licencias libres y SPIRV-Cross ya corre en iOS dentro de MoltenVK. Las librerías MadCommon, MadNoise y MadSDF (BSD) vienen incluidas. Antes de escribirlo hay que confirmar que Apple deja compilar shaders bajados por el usuario (por verificar).
- Paquete de show: una carpeta con todo, que abre igual en otro iPad.
- Versiones del proyecto para volver a la alineación anterior.

**Criterio de salida:**
- El número de capas medido en la Fase 0 se sostiene 30 minutos dentro del editor real.
- Un paquete de show copiado al SSD abre completo después de borrar y reinstalar la app.
- Al menos el 95 % de los 638 Materials de video del repositorio público de MadMapper compilan en el iPad. En el prototipo web compilan 586 (92 %), y eso con WebGL, que es más estricto que glslang.

### Fase 5. Show (3 a 4 semanas)

La parte "profesional como MadMapper".

- Cues: cada uno guarda qué contenido va en qué superficie, nunca la geometría.
- Fundidos entre cues y lista ordenada con duración y avance automático.
- Modo show: geometría bloqueada, toques accidentales ignorados, apagón y congelado.
- Reanudar el último show al abrir.
- Audio reactivo automático con el micrófono o una interfaz USB.
- MIDI Learn: tocar un control en la app, mover una perilla, queda asignado.
- Vigilancia de calor y memoria: baja carga antes de perder cuadros.
- Guía del operador dentro de la app: Bloqueo automático en Nunca, Acceso Guiado, No Molestar.

**Criterio de salida:** un show de 10 cues corre completo con un controlador MIDI, y la prueba de recalibrar pasa.

**Estado:** las dos mitades están escritas. Falta probarlas en el iPad, con un controlador MIDI y con música.

- **Cues, fundidos y MIDI:** en `MapikoCore/Show.swift`, probados en Windows. La prueba de recalibrar es una de ellas y pasa.
- **En la app:**
  - sección "Cues" y modo show con GO, Atrás, Apagón, Congelar, cues, opacidades y Aprender MIDI;
  - el show se reanuda al abrir;
  - la entrada MIDI escucha todo lo conectado.

- **Segunda mitad:**
  - audio reactivo: el espectro y la onda en `MapikoCore/Audio.swift`, probados en Windows, que se encienden solos con el primer shader que pide audio;
  - vigilancia de calor y de memoria: pausa la vista previa, baja la resolución de los shaders y suelta lo que no se usa;
  - la guía de antes del show, que revisa sola lo que puede.

### Fase 6. Endurecimiento y beta (3 a 4 semanas)

- Las ocho pruebas de la tabla de arriba, completas, con resultados escritos.
- Pruebas de caos: jalar el hub, llenar el almacenamiento, memoria baja, cuarto caliente.
- Tú haces al menos tres eventos reales con la app y anotas cada falla o estorbo.

**Criterio de salida:** las ocho pruebas pasan y tus tres eventos salieron sin depender de la laptop.

**Estado:** lo que se programa está escrito; faltan las pruebas, que son tuyas.

- La bitácora diaria mide sola lo que piden las pruebas: el tiempo al primer cuadro al reconectar y al abrir, los cuadros perdidos, el calor, la memoria y los cierres inesperados.
- Si el iPad se llena, la app avisa en vez de quedarse callada.
- La hoja para anotar los resultados es `pruebas/fase-6.md`.

**Solo si decides distribuirla después:** primera sesión guiada en español e inglés, beta por TestFlight con 10 a 20 personas que vivan de esto (la única forma de saber si el público profesional existe y cuánto paga), y precio y publicación en la App Store. Para publicar, Apple pide RFC, CURP y Cédula de Identificación Fiscal; el IVA y el ISR hay que verlos con contador.

**Total estimado de la versión 1:** 16 a 23 semanas de trabajo enfocado, contando la Fase 1 en paralelo con la Fase 0.

## Después de la versión 1: el resto de MadMapper

Para tener todas las funciones de MadMapper 6.2 que caben en un iPad. Cada fase termina en algo que usas en un trabajo real. Las semanas son estimaciones mías, igual que las de arriba.

| Fase | Qué trae | Semanas |
|---|---|---|
| 7. Show Sequencer | Timeline con keyframes (ninguna, lineal, bezier), pistas de cues, montaje con fundidos, audio con ecualizador, OSC, MIDI, color y deslizadores. Marcadores (pausa, bucle, ir a), clips y copias fantasma, bancos, Tasks con botón GO, subtítulos SRT, y exportar el show a video y audio | 8 a 12 |
| 8. Control y red | OSC de entrada y salida con OSCQuery, MIDI con respuesta y por aparato, superficies de control (APC, Launchpad), controles de juego, Ableton Link, reloj MIDI, código de tiempo LTC y Art-Net. Módulos: osciladores, macro, combinador, ruido, agendas por calendario y por horario, PJLink, velocidad maestra y congelar | 5 a 8 |
| 9. Superficies y fuentes | Líneas, trazo libre, importar SVG, Lottie, texto, superficies 3D con OBJ, calibración y luces, grupos de sombra, plantilla de muro de video, modo vista previa, buffers y loopback, retraso por salida, página web como medio, cámara y capturadora USB, NDI de entrada y salida, seguimiento de manos, cuerpo y cara | 8 a 12 |
| 10. DMX y LED | Art-Net y sACN de salida, fixtures (punto, línea, círculo, bezier), editor de fixtures, tiras y matrices, luces móviles con deslizadores, HSI y CIE xy, monitor DMX, grabar y reproducir DMX (MadLight) | 8 a 12 |
| 11. Láser | Superficies de láser, Materials de láser (el formato ya está documentado), vectorizar video, salida a DACs de red (Ether Dream, IDN, LaserCube), seguridad con armado y máscaras, exportar ILDA, PONK | 8 a 12 |
| 12. Varios proyectores | Una salida ancha hacia un divisor de video que la reparte entre 2 a 4 proyectores, con soft-edge y compensación del nivel de negro | 3 a 5 |
| 13. Escáner | Calibrar con luz estructurada usando la cámara del iPad, como el Space Scanner | 4 a 6 |

**Orden de trabajo (cambiado el 11 de diciembre de 2026):** lo que se pueda probar en el iPad va primero.

1. La Fase 8, empezando por el MIDI, para probarla con el M-Audio Oxygen Pro Mini.
2. La Fase 13, el escáner.
3. Lo que falta de la Fase 7.
4. Las Fases 9, 10, 11 y 12.

**Fase 7, estado:** la primera parte está escrita. Trae timelines con keyframes en la opacidad y los controles de los shaders, con las cuatro interpolaciones de MadMapper. También trae grabar moviendo los controles, la pista de cues y marcadores de pausa, bucle e ir a. GO reproduce la timeline. La segunda parte trae pistas de audio con forma de onda, volumen y ecualizador de cuatro bandas, sincronizadas con la aguja; mientras suenan, los shaders las oyen.

Lo que falta de la fase:

- clips y copias fantasma, bancos y Tasks;
- montaje y subtítulos SRT;
- pistas de OSC, MIDI, color y deslizadores;
- exportar el show a video y audio.

**Fase 8, estado:** la primera parte, MIDI para todo, y la segunda, tempo y osciladores, están escritas.

- "Aprender MIDI" funciona fuera del modo show.
- Se puede asignar cualquier control de un shader (cada componente de un punto o de un color), sus botones, la opacidad, la timeline y cada marcador.
- Una asignación puede valer solo para el controlador que la mandó.
- Hay tempo global: a mano, con tap (también por MIDI) o siguiendo el reloj MIDI de un controlador.
- Los osciladores (seno, triángulo, sierra, cuadrada y azar suave) mueven solos una opacidad o un control de shader, al tempo o en segundos.

Falta:

- la respuesta MIDI y las superficies de control (APC, Launchpad);
- OSC con OSCQuery, controles de juego, Ableton Link y LTC;
- los demás módulos (macro, combinador, ruido), las agendas, PJLink y la velocidad maestra.

**Total para la paridad:** 44 a 67 semanas más, después de la versión 1. Todo junto son de 60 a 90 semanas, unos 14 a 21 meses de trabajo enfocado. El orden se puede cambiar si un trabajo pide algo antes.

## Lo siguiente: Windows

Cuando la versión 1 del iPad funcione, sigue Windows. `MapikoCore` ya compila y pasa sus pruebas en Windows, así que el warp, el modelo del proyecto, los cues y el guardado se reusan tal cual. Lo que se rehace es lo que depende de Apple: el dibujo (Metal no existe en Windows), el video, el MIDI y la interfaz. Por eso `MapikoCore` se mantiene sin nada de Apple. Cómo se hace esa parte se decide cuando toque.

## Paridad con MadMapper 6.2

MadMapper 6.2.0 salió el 6 de noviembre de 2026 y es la versión más reciente al 10 de diciembre; no hay beta más nueva. La lista sale de toda su documentación y de sus notas de versión, en [madmapper_paridad_y_shaders.md](research_notes/App%20de%20mapping%20para%20iPad/madmapper_paridad_y_shaders.md) y [madmapper_pro_benchmark.md](research_notes/App%20de%20mapping%20para%20iPad/madmapper_pro_benchmark.md).

Cada función cae en uno de tres grupos:

- **iPad:** se hace con el iPad solo.
- **Con equipo:** se hace si conectas algo más, casi siempre por red.
- **No:** el iPad no lo permite; se indica el sustituto.

"(sin verificar)" marca lo que depende de algo de iPadOS que todavía no se prueba.

### Mapeo y superficies

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Cuadros, triángulos, círculos; nombre, orden, ocultar, candado, grupo, duplicar | iPad | | 3 |
| Perspectiva por esquinas, malla, bezier en malla y máscaras, difuminado | iPad | | 3 |
| Precisión: empuje de 1 y 10 px, lupa, soldar, selección múltiple | iPad | | 3 |
| Recorte de entrada (un medio repartido entre superficies) | iPad | | 3 |
| Modos de mezcla, opacidad, voltear, color por superficie | iPad | | 4 |
| Grupos de sombra (máscaras y mezcla dentro del grupo) | iPad | | 9 |
| Líneas con trazo libre, grosor y uniones; importar SVG como líneas | iPad | | 9 |
| Superficies 3D con OBJ, calibración por pares de puntos, luces 3D | iPad | Metal lo dibuja; la interfaz es lo pesado | 9 |
| Plantilla de muro de video con compensación de marco | iPad / con equipo | En una sola pantalla con el iPad; en varias pantallas, con un divisor de video | 9 / 12 |
| Modo vista previa (preparar superficies ocultas) | iPad | | 9 |
| Arrastrar un archivo y crear un cuadro con su proporción | iPad | | 4 |

### Medios y contenido

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Videos MP4, MOV y M4V en H.264 y HEVC | iPad | Por hardware | 2 y 4 |
| ProRes, MKV, AVI, WebM, WMV, FLV y otros | iPad | Por software, con FFmpeg: gasta más batería y calor. ProRes no tiene hardware en este iPad | 4 |
| HAP | iPad (sin verificar) | Depende de la prueba de texturas BC de la Fase 0 | 4 |
| Imágenes: JPG, PNG, HEIC, TIFF, PSD, EXR, WebP, GIF, SVG, PDF y RAW | iPad | Con el lector de imágenes del sistema; DDS, SGI y JPEG 2000 por verificar | 4 |
| Carpetas de imágenes que se actualizan solas | iPad | Solo carpetas a las que el iPad da acceso | 4 |
| Bucle, una vez, ida y vuelta, cuadros al azar; puntos de entrada y salida | iPad | | 4 |
| Shaders ISF, Materials y Surface FX de MadMapper sin modificar | iPad | Ya funciona en el prototipo (586 de 638 en el navegador) | 4 |
| Materials de láser | iPad para verlos; con equipo para proyectarlos | Se dibujan en pantalla; para un láser real hace falta un DAC | 11 |
| Generadores: texto, cronómetro, gráfica de audio, partículas, patrón de prueba | iPad | | 4 y 9 |
| Editor de código de shaders | iPad | | 9 |
| Mad AI (crear shaders con IA) | iPad | Con un modelo de IA por internet, si lo quieres | Opcional |
| Biblioteca en línea de MadMapper | No | Es un servicio de su cuenta. Sustituto: importar carpetas, o el repositorio público de Materials | — |
| Página web como medio | iPad | | 9 |
| Lottie | iPad | | 9 |
| Subtítulos SRT, y los que vienen dentro de un MKV | iPad | | 7 |
| Montaje (editor con fundidos que se vuelve un medio) | iPad | | 7 |
| Cámara en vivo | iPad | La cámara del iPad, o una webcam o capturadora USB (UVC) | 9 |
| Entrada y salida NDI | Con equipo | Red local; sustituye a Syphon y Spout | 9 |
| Syphon y Spout | No | Existen solo en Mac y en Windows. Sustituto: NDI | — |
| Quartz Composer | No | Solo existe en Mac. Sustituto: ISF | — |
| Bloques de Notch | No | Notch solo corre en Windows. Sustituto: Notch en una PC mandando por NDI | — |
| Archivos .tox de TouchDesigner | No | Necesitan TouchDesigner. Sustituto: TouchDesigner en una PC mandando por NDI y OSC | — |
| Capturar la ventana de otra app | No | iPadOS no lo deja. Sustituto: NDI desde otra máquina | — |
| Seguimiento de manos, cuerpo y cara (MediaPipe) | iPad | Con Vision, el reconocimiento de Apple, o con MediaPipe para iPad | 9 |
| Kinect y RealSense | No | No hay controladores para iPad. Sustituto: el seguimiento de cuerpo con la cámara | — |

### Show, tiempo y control

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Escenas y cues con fundido; mapeo separado de los cues | iPad | | 5 |
| Show Sequencer: timeline, keyframes, marcadores, clips, bancos, fantasmas | iPad | | 7 |
| Tasks con botón GO (estilo teatro) | iPad | | 7 |
| Pistas de audio con ecualizador; enlazar audio a la opacidad | iPad | | 7 |
| Efectos de audio VST3 | No | No existen en iPad. Sustituto: Audio Units (AUv3), que sí existen | 7 |
| Efectos Audio Unit | iPad | AUv3 | 7 |
| Audio reactivo: bandas, BPM, ataque y caída, curvas | iPad | | 5 |
| MIDI Learn, respuesta, por aparato, superficies de control APC y Launchpad | iPad | Por USB o Bluetooth | 5 y 8 |
| Controles de juego | iPad | | 8 |
| OSC y OSCQuery | iPad | Por red local | 8 |
| Ableton Link y reloj MIDI | iPad | | 8 |
| Código de tiempo LTC y Art-Net | iPad / con equipo | LTC por la entrada de audio; Art-Net por red | 8 |
| Módulos: osciladores, macro, combinador, ruido, salida MIDI y OSC | iPad | | 8 |
| Agendas por calendario, horario, al arrancar, en reposo | iPad | Solo con la app abierta y el iPad despierto | 8 |
| Controlar proyectores por PJLink | Con equipo | Proyector en red; el Epson 8350 no tiene red | 8 |
| Arduino con Firmata | Con equipo (sin verificar) | Por Bluetooth; por cable USB-serie es probable que no | 8 |
| Datos de clima y contaminación | iPad | Por internet | 8 |
| Comandos para apagar o reiniciar la computadora | No | iPadOS no deja que una app apague el iPad | — |
| Velocidad maestra, congelar motor, congelar salida | iPad | | 8 |
| Exportar el show a video (H.264, HEVC, HAP) y a audio | iPad | ProRes por software, lento | 7 |
| Exportar a MiniMad | No | El iPad mismo es el reproductor | — |
| Ventanas del editor que se separan | No | Una app de iPad tiene una ventana por escena | — |

### Salidas

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Una salida de video limpia, sin interfaz | iPad | | 2 |
| Patrón de prueba, imagen y máscara de fondo por salida | iPad | | 2 y 9 |
| Retraso de cuadros y antialiasing por salida | iPad | | 9 |
| Buffers de video y láser, loopback | iPad | | 9 |
| Varias salidas de video | Con equipo (sin verificar) | El iPad tiene una sola salida. Un divisor (Matrox TripleHead2Go o QuadHead2Go, Datapath FX4) recibe una imagen ancha y la reparte. Falta probar que el iPad mande esas resoluciones anchas | 12 |
| Soft-edge y compensación del nivel de negro | Con equipo | Con el divisor de arriba | 12 |
| Salida por tarjeta Blackmagic | No | La salida del iPad la reemplaza | — |

### DMX, LED y láser

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Art-Net y sACN de salida y entrada | Con equipo | Nodo Art-Net o tiras que lo reciban por red | 10 |
| Interfaces DMX por USB (Enttec, DMXking, garageCube) | No (sin verificar) | iPadOS no trae controladores para ellas. Sustituto: nodo Art-Net | — |
| Fixtures, tiras, matrices, bezier, editor de fixtures | iPad | | 10 |
| Luces móviles, HSI y CIE xy, monitor DMX | Con equipo | | 10 |
| Grabar y reproducir DMX (MadLight) | Con equipo | | 10 |
| Láser por Ether Dream, IDN, LaserCube por red, ShowNET y PONK | Con equipo | DAC de láser en red | 11 |
| Láser por Helios USB o LaserCube USB | No (sin verificar) | Sustituto: los modelos en red | — |
| Pangolin FB3 y FB4 | No | MadMapper los maneja a través de Pangolin Beyond, que solo corre en Windows | — |
| Vectorizar video para láser | iPad | | 11 |
| Seguridad del láser: armado, intensidad, máscaras | iPad | Obligatorio antes de prender un láser real | 11 |
| Escáner de LEDs y escáner de láser | Con equipo | La cámara del iPad viendo los LEDs o el láser | 13 |
| Escáner de espacio con cámara Canon | No | MadMapper usa el SDK de Canon, que no existe en iPad. Sustituto: la cámara del iPad, con menos resolución | 13 |

### Proyecto

| Función | En el iPad | Cómo, o con qué se sustituye | Fase |
|---|---|---|---|
| Autoguardado, versiones, juntar medios en un paquete | iPad | | 3 y 4 |
| Combinar proyectos y exportar archivo del proyecto | iPad | | 4 |
| Abrir proyectos `.mad` de MadMapper | No (sin verificar) | El formato no está documentado. Sustituto: rehacer el mapeo; los Materials sí se reusan | — |

**Resumen:** casi todo cabe en el iPad. Lo que de verdad no se puede son cosas de Windows o Mac (Syphon, Spout, Notch, TouchDesigner, Quartz, VST3, Pangolin Beyond) y aparatos USB sin controladores para iPad (DMX por USB, Kinect, RealSense, cámaras Canon, láseres USB). Casi todo eso tiene sustituto por red: NDI, Art-Net y DACs de láser en red. Varias salidas necesitan un divisor de video.

## Plan B mientras tanto

Si tienes un evento antes de que Mapiko esté lista, la Y700 cumple los mínimos de MadMapper 6, que se renta desde €39 al mes sin renovación automática. Va justa de potencia y su Windows 10 ya no recibe soporte, así que conviene tenerla desconectada de internet en el show.

## Riesgos

| Riesgo | Qué tan probable | Qué se hace |
|---|---|---|
| Una versión nueva de iPadOS rompe la salida al proyector | Alta. Pasó con iPadOS 27 en varias apps | La escena del proyector queda aislada en un módulo. Se prueba cada beta del sistema antes de que salga |
| El ciclo de compilación en la nube hace muy lento el trabajo | Media | Lógica probada en Windows, cambios agrupados y la Mac mini como salida |
| El iPad sostiene menos capas de las estimadas | Media | Se mide en la Fase 0 y el diseño se ajusta al número real |
| Tu proyector no recibe 1080p limpio | Baja: el Epson 8350 es 1080p nativo y acepta 1080p60 por HDMI | La prueba del borde de 1 pixel de la Fase 0 lo confirma. Si el borde sale cortado, el proyector está recortando la orilla de la imagen (sobrebarrido u overscan): se busca esa opción en su menú y se apaga |
| La firma gratis caduca a medio uso, o Apple bloquea el Apple ID gratis | Alta: caduca cada 7 días por diseño, y en otoño de 2026 hubo bloqueos | Volver a firmar el día antes de cada uso, usar un Apple ID aparte del tuyo, y pagar los US$99 antes del primer evento que importe |
| El sistema mata la app por memoria en pleno show | Media | Presupuesto de 3 GB, colas de cuadros cortas y vigilancia de memoria |
| Los 64 GB no alcanzan | Alta | Medios en SSD externo, con verificación antes del show |
| El público profesional es demasiado chico para vivir de la app | Desconocida | La beta de la Fase 6 lo contesta. La app te sirve a ti aunque no se venda |
| Las citas del informe no son literales | Conocida | Verificar cualquier frase antes de usarla en publicidad |
| Apple no deja compilar en el iPad shaders que baja el usuario | Baja para uso personal; sin verificar para la App Store | Las apps de iPad compilan shaders de Metal desde texto al abrirse, que es lo mismo. Se confirma antes de la Fase 4 |
| Los Materials de la biblioteca en línea traen código de Shadertoy con licencia no comercial | Conocida: 297 de 582 mencionan Shadertoy | Solo se incluyen los Materials de fábrica y las librerías BSD. Lo demás lo importas tú |

## Lo que necesito de ti para arrancar

1. Darme el visto bueno para crear el repositorio privado en GitHub y subir el proyecto.
2. Crear un Apple ID gratis solo para firmar, e instalar iTunes, iCloud y Sideloadly en Windows (pasos en `App/LEEME.md`).
3. Conseguir un hub o adaptador USB-C a HDMI con entrada de corriente.

La Fase 1 no depende de nada de esto y puede empezar ya.
