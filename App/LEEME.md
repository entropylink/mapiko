# App del iPad

Mapea varias superficies: cuadros, triángulos y círculos.

- **Editor:** el iPad muestra el cuadro del proyector con el contenido ya dibujado, así que se puede mapear con o sin proyector. Encima van los contornos y los puntos que se arrastran.
- **Contenido:** cada superficie lleva el suyo, sea la rejilla de alineación, blanco, una imagen o un video en bucle.
- **Patrón de prueba:** conserva el de la Fase 0, con borde de 1 pixel, rejilla cada 120 pixeles, cruz al centro, la resolución real y un cuadro verde que da una vuelta cada 4 segundos.
- **Panel del iPad:** muestra lo que el sistema dice de la salida, el medidor de cuadros, la temperatura y si hay texturas BC.

## Cómo llega al iPad sin pagar a Apple

1. Al subir un cambio a GitHub, un Mac de GitHub compila la app y deja `Mapiko.ipa` sin firmar. Queda en la pestaña Actions del repositorio como artefacto `Mapiko-ipa` y dura 14 días. Desde esta carpeta también se baja con `gh run download --name Mapiko-ipa`.
   Para compilar sin haber cambiado nada: en GitHub, pestaña Actions > "IPA para el iPad" > Run workflow, o `gh workflow run ipa.yml` desde esta carpeta.
2. Sideloadly, en Windows, la firma con un Apple ID gratis y la instala por cable.

Los minutos del Mac de GitHub salen de la misma bolsa gratis mensual que todos tus repos privados. Cuando se acaba, GitHub ni arranca la compilación y avisa "recent account payments have failed or your spending limit needs to be increased". Eso pasó en noviembre de 2026: la compilación diaria de Windows de `mangos-tbc-nostalgia` se gastó la bolsa en cuatro días. En github.com/settings/billing se ve cuánto queda y cuándo se reinicia.

### La primera vez

1. En Windows instala iTunes e iCloud **de la página de Apple**, no los de Microsoft Store. Luego instala Sideloadly desde [sideloadly.io](https://sideloadly.io/), que tiene los enlaces a los tres.
2. Crea un Apple ID gratis solo para esto y no uses el tuyo. Sideloadly te pide la contraseña, y Apple ha bloqueado cuentas gratis que firman apps (en otoño de 2026 hubo varios casos).
3. Conecta el iPad por USB-C y toca "Confiar" en el iPad.
4. En Sideloadly arrastra `Mapiko.ipa`, escribe el Apple ID nuevo y dale Start.
5. En el iPad activa Ajustes > Privacidad y seguridad > Modo de desarrollador. El iPad se reinicia.
6. En Ajustes > General > VPN y gestión de dispositivos, confía en el perfil del Apple ID nuevo.

### Lo que hay que saber

- **La firma gratis dura 7 días.** Después la app ya no abre hasta volver a firmarla con Sideloadly. Su renovación automática lo hace sola si la PC está prendida. Antes de usarla en algo que importe, vuelve a firmarla el día anterior.
- El Apple ID gratis permite 3 apps instaladas así a la vez y 10 identificadores de app nuevos por semana.
- Si Sideloadly da el error `0xe8008024` ("banned provisioning profile"), crea otro Apple ID gratis.
- Mientras dure la Fase 0, no actualices el iPad a iPadOS 27: cambia la forma de pedir la pantalla externa, y esta app está hecha para iPadOS 26.

## En la Mac

El mismo código corre en la Mac con Mac Catalyst (la interfaz del iPad, escalada). Pide Apple Silicon (M1 en
adelante) y macOS 26. GitHub la compila con `.github/workflows/mac.yml` y deja `Mapiko-Mac.zip` (artefacto
`Mapiko-mac`), firmada "ad hoc": no hace falta Sideloadly ni cuenta de Apple, y no caduca.

- Descomprime el zip y arrastra Mapiko.app a Aplicaciones. La primera vez macOS no la deja abrir: Ajustes del
  Sistema > Privacidad y seguridad > "Abrir de todos modos". (O en Terminal: `xattr -dr com.apple.quarantine
  /Applications/Mapiko.app`.)
- La salida es una ventana: en la píldora de arriba, Open Projector Window. Se arrastra a la pantalla del
  proyector y se pone en pantalla completa con Control-Comando-F. Cerrarla detiene la salida. El lienzo no
  cambia de resolución con la ventana: se estira a lo que mida.
- Lo de Mapiko vive en Documentos/Mapiko (el proyecto, la biblioteca de shaders, la bitácora).

## Las pruebas de la Fase 0

En el panel, pon "Salida" en "Patrón de prueba".

Conecta el hub al proyector por HDMI y a la corriente, y abre la app.

1. **Salida limpia.** El proyector debe mostrar el patrón con el borde blanco completo en los cuatro lados. Si falta un lado, apaga el sobrebarrido (overscan) en el menú del Epson. Anota los "Modos que ofrece".
2. **Si el proyector muestra la pantalla del iPad** en vez del patrón, activa la duplicación de pantalla en Ajustes > Pantalla y brillo y vuelve a abrir la app. Desde diciembre de 2026, la escena del proyector va declarada en el Info.plist: sin eso, en iPadOS 26 el sistema solo duplicaba el iPad.
3. **Texturas BC.** Anota el sí o no; decide si algún día entra HAP.
4. **Algo sale mal.** Con el patrón en el proyector, bloquea el iPad y luego cambia de app. Anota qué ve el público: negro, imagen congelada o la pantalla del iPad.
5. **Resistencia.** Deja el patrón 30 minutos conectado a corriente. El cuadro verde no debe brincar. Anota la temperatura al final.

La prueba de varios videos HEVC queda para la siguiente versión. Anota los resultados en `pruebas/fase-0.md` o mándame una foto de la pantalla del iPad y otra de la pared.

## La prueba de la Fase 2: un video sobre una caja

1. Pon una caja frente al proyector. En el panel elige "Salida: Mapeo". La primera superficie ya trae la rejilla de alineación.
2. Arrastra las cuatro esquinas hasta que el borde blanco caiga en las orillas de una cara de la caja. Afina con las flechas: 1 pixel del proyector por toque, o 10 con "×10". Las líneas de la rejilla deben verse rectas sobre la caja y la flecha debe quedar arriba.
3. "Importar imagen o video…" abre Archivos. Si el video está en Fotos, primero guárdalo en Archivos desde Fotos (Compartir > Guardar en Archivos). Se usan videos H.264 o HEVC. El video se repite sin sonido.
4. Con el iPad conectado a la corriente, toca "Reiniciar el contador" y deja correr el video 30 minutos. Al final anota en `pruebas/fase-0.md` los cuadros por segundo, los cuadros perdidos y la temperatura. La meta es 60 de 60 y 0 perdidos.
5. Desconecta y vuelve a conectar el cable del proyector 20 veces. La app no debe cerrarse, y la salida debe volver sola con el video donde iba.

El mapeo se guarda solo: al cerrar y abrir la app, las esquinas y el contenido siguen igual. Si conectas un proyector de otra resolución, la superficie se escala para quedar en el mismo lugar.

## Dónde está cada cosa

- **Barra de arriba:**
  - El estado del proyector, en el centro. Al tocarlo se abre lo del sistema: qué sale (Mapeo o Patrón de prueba), los datos del proyector, el medidor de cuadros, el iPad y la bitácora.
  - A la derecha van deshacer y rehacer, "Aprender MIDI" (se pone cian mientras está encendido), el menú Proyecto y el botón Show.
  - El menú Proyecto tiene las versiones, "Guardar copia del show…" y "Abrir un show…".
- **Lienzo:** a la izquierda. Abajo tiene lo elegido, las flechas, "×10", "Soldar", "Previa" (ver el contenido en el iPad), "Mira" y "Foto" (la foto de fondo). Arriba a la derecha va el zoom; arriba a la izquierda, con un punto elegido, "Hacer curva" o "Hacer pico" y "Quitar".
- **Columna de la derecha:** tiene tres pestañas.
  - **Superficies:** agregar, la lista y la forma de la elegida.
  - **Contenido:** lo que lleva la elegida, la opacidad, la mezcla, el efecto, los controles del shader y el recorte.
  - **Show:** cues, timelines, tempo, MIDI y audio.

## El editor (Fase 3)

- **Elegir y mover:**
  - Toca una superficie para elegirla. Arrastra sus esquinas, o arrástrala desde adentro para moverla entera.
  - Tocar fuera de todas quita la elección.
  - Si la superficie tiene malla, sus puntos también se arrastran.
- **Afinar:** las flechas de abajo empujan el punto elegido 1 pixel del proyector por toque, o 10 con "×10". Si dejas una apretada, sigue moviendo, primero despacio y luego rápido. Si no hay punto elegido, mueven la superficie entera. Con teclado, sirven las flechas, y Mayús empuja 10.
- **Esquinas soldadas:** dos esquinas que caen en el mismo lugar se mueven juntas. Al soltar una cerca de otra, se pega. Se apaga con "Soldar esquinas".
- **Deshacer y rehacer:** con los botones de abajo, o con ⌘Z y ⌘⇧Z en un teclado. Varios empujes seguidos cuentan como un solo paso.
- **La lista "Superficies":**
  - "Agregar" pone un cuadro, un triángulo, un círculo, una línea o una máscara. Sale vacía (Empty, transparente),
    así se agrega en pleno show sin que se asome nada en la proyección; la rejilla se pone a mano con "Alignment
    grid". Mientras un video abre o un shader compila tampoco sale la rejilla: no se dibuja nada hasta su primer
    cuadro. Solo el primer show de la app empieza con la rejilla.
  - El ojo oculta una superficie y el candado evita moverla por accidente.
  - En "Superficie elegida" se cambian el contenido, la malla de ajuste (3×3 a 8×8), el borde difuminado, el nombre y el orden. También ahí se duplica o se borra.
- **Medios:** cada archivo importado queda en la lista de contenidos y se puede poner en varias superficies. Los videos que ninguna superficie visible usa se pausan solos.
- **Vista previa:** "Ver el contenido en el iPad" se puede apagar para ahorrar batería durante un show.
- **Lupa:** mientras arrastras un punto, arriba del dedo aparece lo que tapa, cuatro veces más grande, con una cruz en el lugar exacto.
- **Zoom:** pellizca con dos dedos (o en el trackpad) para acercar hasta 24×. Recorre con dos dedos, con la rueda del mouse o, con zoom puesto, arrastrando un dedo donde no hay superficie. Los botones de arriba a la derecha también acercan y alejan; con un punto elegido, acercar lo trae al centro. Tocar el porcentaje vuelve a ver todo.
- **Mira:** "Mira" pone una cruz cian que atraviesa el lienzo, con las coordenadas en pixeles del proyector. Sigue al punto que arrastras, al dedo, al mouse o, si no, al punto elegido.
- **Puntos y curvas (todas las formas):**
  - Con una superficie elegida, cada tramo tiene un + a la mitad. Tócalo y aparece un punto nuevo ahí; si arrastras sin soltar, ya lo vas moviendo.
  - En un cuadro, un triángulo o un círculo, las esquinas siguen dando la perspectiva. Los puntos nuevos van sobre sus lados y el contenido se dobla con ellos. Un lado recto sigue siendo perspectiva exacta. En el círculo, los puntos viven en su cuadro, que se ve punteado.
  - En una línea, los puntos la vuelven una cinta que sigue la curva.
  - Elige un punto y, arriba a la izquierda del lienzo, "Hacer curva" le pone asas (sigue a sus vecinos). Las asas son cian y se arrastran; la del otro lado queda opuesta para que la curva pase suave. "Hacer pico" se las quita.
  - "Quitar" borra un punto agregado o un punto de máscara. Las esquinas de un cuadro, un triángulo o un círculo no se quitan.
  - Un punto agregado sin asas se dibuja como cuadro, y con asas, redondo.
- **Línea:** se mueve por sus dos extremos; el grosor se cambia de pixel en pixel en "Superficie elegida". El contenido corre a lo largo.
- **Máscara:** tapa de negro lo que tiene abajo en la lista (lo de arriba no). Sus puntos se arrastran como esquinas y la curva pasa por todos.
  - Toca un + para agregar un punto. Toca un punto para quitarlo, volverlo pico (esquina dura, dibujado como cuadro) o moverle las asas.
  - "Tapa" elige entre lo de adentro y lo de afuera.
  - "Edge Softness" (en la forma de la elegida) va de borde duro (Hard, hasta la izquierda) a muy difuminado,
    hasta 40 % del alto del proyector. La perilla va al cuadrado: la primera mitad es para afinar los bordes
    suaves. Sirve igual en cuadros y círculos (ahí, hacia adentro de la figura) y en todas las elegidas a la vez.
- **Grupos:** en "Grupo", junta superficies con un nombre. Al arrastrar una desde adentro, se mueve todo el grupo, menos las que tienen candado.
- **Recorte de entrada:** con una imagen o un video puesto, "Recorte de entrada" elige qué parte usa la superficie. Sirve para repartir un video entre varias.
- **Foto de fondo:** toma una foto de la pared parado junto al proyector y elígela en "Foto de fondo". Se ve en el editor, con la opacidad que quieras, para trazar encima; nunca sale por el proyector.
- **El proyecto:** todo se guarda solo, con cada cambio, en `Proyecto.mapiko`. En la app Archivos está en "En mi iPad > Mapiko". Trae el mapeo, los medios y la foto de fondo.

## Medios y show (Fase 4, primera mitad)

- **Importar:**
  - "Importar de Archivos…" sirve también para un SSD o una memoria conectada al iPad.
  - "De Fotos…" trae imágenes y videos del carrete.
- **Revisión de videos:** al importar un video, la app revisa si el iPad lo va a reproducir con soltura.
  - Avisa si es HAP, ProRes, de un códec raro, más grande que 4K o de más de 60 cuadros por segundo.
  - Si convertirlo lo arregla, ofrece convertirlo a HEVC del tamaño del proyector (Full HD, o 4K si el proyector es más grande).
  - La conversión corre sola, con su avance arriba de la lista. Al terminar, las superficies pasan al video convertido y la copia original dentro del proyecto se borra; el archivo de donde lo importaste no se toca.
  - HAP no se puede convertir en el iPad: hay que convertirlo en la computadora.
- **Generadores:** en "Contenido > Generadores" hay seis que se dibujan solos, sin importar nada: Ondas de color, Franjas, Arcoíris, Ruido, Anillos y Respiración.
- **Opacidad y mezcla:** en "Superficie elegida".
  - Normal tapa lo de abajo.
  - Suma junta la luz.
  - Pantalla es como la suma, pero sin quemar los claros.
  - Multiplicar oscurece.
- **Versiones:** en "Show".
  - Cada vez que abres la app se guarda una versión del mapeo, y "Guardar versión ahora" guarda otra.
  - "Volver a una versión" regresa a la alineación de ese momento, y se puede deshacer.
  - Se quedan las 40 más nuevas.
- **Paquete de show:** `Proyecto.mapiko` ahora se ve en Archivos como un solo archivo, con todo adentro.
  - "Guardar copia del show…" lo guarda donde elijas: el SSD, iCloud u otra carpeta.
  - "Abrir un show…", o tocar un `.mapiko` en Archivos, lo abre en lugar del de ahora. El de ahora no se borra: queda en "Mapiko > Anteriores".

**Prueba de salida del paquete:**

1. Guarda una copia del show en el SSD.
2. Borra la app y vuelve a instalarla con Sideloadly.
3. Abre la copia desde el SSD.

Tiene que verse todo igual: superficies, medios y foto.

## Shaders (Fase 4, segunda mitad)

Mapiko abre shaders ISF (los de isf.video, con varios pases) y los Materials y Surface FX de MadMapper sin editarlos. El iPad los compila: glslang y SPIRV-Cross los llevan a Metal (ver `../Mapiko/LEEME.md`).

- **Ponerlos:** en "Contenido > Shaders" de la superficie elegida.
  - "Ejemplos de Mapiko" trae 4: rayas, ondas, eco (deja estela) y caleidoscopio.
  - "Materials de MadMapper" trae los 42 de fábrica (licencia Apache 2.0).
  - Al elegir uno se copia dentro del proyecto, así que viaja con el show. Los que trae Mapiko se ponen al día
    solos al abrir el show con una versión nueva de la app (sus valores movidos se quedan), así un slider nuevo
    o un arreglo llega también a los shows de antes.
- **Importar los tuyos:** con "Importar de Archivos…".
  - Elige la carpeta de un Material, o el `.fs` junto con sus `.vs`, `.glsl` e imágenes.
  - Las librerías MadCommon, MadNoise y MadSDF ya vienen en la app.
- **Efectos:** los Surface FX y los filtros ISF (los que reciben `inputImage`) van en "Efecto", encima de una imagen, un video o un shader.
  - Vienen 25 efectos para video: Video Look, RGB Split, Glitch, LED Pixels, Echo Trails, Neon Edges, Mirror, Ripple, Zoom Pulse, Tunnel, Hue Cycle, Duotone, Strobe, VHS, Slices, Twirl, Glow, Video Particles, Halftone, Shake, Wave Warp, Heat Vision, Blur, Posterize y el caleidoscopio.
  - Se configuran igual que un shader: Motion Presets, el sonido de cada slider (kick, snare, hats, bass, melody, level) y su loop. Master › Mix mezcla el efecto con el video y ningún preset lo mueve.
  - **Varios a la vez:** "Add Effect" pone uno encima de los demás. Se aplican en el orden de la lista, cada uno sobre lo que dejó el anterior; Up y Down los reordenan, Change abre la galería para cambiar ese, y cada uno tiene sus propios valores, sonidos, loops y MIDI.
  - **Random Effects** (el dado): de uno a tres efectos al azar en lugar de los que había, con sus sliders movidos al azar y un sonido para cada uno con Smart Mix, Smooth Random o Punchy. Es una base: cada toque da otra.
  - Los shows de antes abren con su efecto tal cual (el primero de la pila guarda sus valores con el nombre solo; los demás, con "id·nombre"). Ver `EfectoDeCapa`.
- **Controles:** cada entrada del shader sale abajo, en "Shader" o "Efecto": deslizadores, interruptores, menús, colores y botones.
  - Mover uno se deshace como cualquier cambio.
  - Los generadores de los Materials (animadores, filtros, contadores) corren solos.
- **Compilación:**
  - Un shader compila en segundo plano la primera vez. Mientras tanto se ve la rejilla.
  - Si no compila, el error sale en rojo con el archivo y la línea.
- **Pendiente:** las entradas de imagen llegan en negro. Las de audio ya llegan (ver la Fase 5).

**Pruebas de salida de la Fase 4:**

1. **Materials:** al menos el 95 % de los 638 Materials de video de MadMapper compilan. Lo mide GitHub en cada cambio del paquete (workflow "Materials de MadMapper en Metal"); el resultado queda en el resumen de la corrida.
2. **30 minutos:** pon un shader distinto en cada superficie, más un video con un efecto encima. Déjalo 30 minutos con el proyector.
   - No debe trabarse ni calentarse de más.
   - El medidor tiene que seguir en 60 cuadros por segundo.
3. **Paquete:** repite la prueba del paquete de arriba con shaders puestos. Deben volver con sus valores.

## Cues, modo show y MIDI (Fase 5, primera mitad)

Un cue guarda qué lleva cada superficie y cómo se ve: contenido, opacidad, mezcla, si está oculta, el efecto y los valores de sus shaders. Nunca guarda dónde está la superficie. Los cues viven en `show.json`, aparte del mapeo, y viajan en el paquete de show.

- **Guardar cues:** en la sección "Cues" del panel.
  - "Guardar cue nuevo con lo de ahora" lo pone después del actual.
  - Toca un cue para ir a él.
  - Déjalo apretado para actualizarlo, renombrarlo, cambiar su fundido, hacer que pase solo al siguiente, moverlo o borrarlo.
- **Fundidos:** cada cue dice cuántos segundos tarda en entrar; 0 es un corte.
  - Con el mismo contenido, la superficie cambia poco a poco de opacidad y de valores.
  - Con otro contenido, se dibujan los dos, uno encima del otro.
  - Ir a un cue se puede deshacer, como cualquier cambio.
- **Modo show:** "Entrar a modo show…" abre primero la lista de antes del show (ver abajo).
  - El editor deja de responder a los dedos y el panel enseña solo GO, Atrás, Apagón, Congelar, la lista de cues y la opacidad de cada superficie.
  - GO también va con la barra espaciadora de un teclado.
  - Un cue con duración pasa solo al siguiente. Congelado se detiene.
  - Para salir, deja el dedo apretado sobre "Mantén apretado para salir del modo show".
- **Reanudar:** si la app se cierra, al abrirla vuelve al mismo cue y al modo show si estaba en él.
- **MIDI:** conecta el controlador por USB al adaptador del iPad.
  - Enciende "Aprender MIDI" en el modo show.
  - Toca un botón, un cue o una opacidad: se pone naranja.
  - Mueve o aprieta el control MIDI. Queda asignado y su nombre sale junto al botón.
  - Las notas y los CC disparan los botones al apretarlos; un fader o una perilla mueve la opacidad.
  - Un control hace una sola cosa: asignarlo a otra le quita la anterior.

## Audio, calor y guía del operador (Fase 5, segunda mitad)

- **Audio reactivo:** los shaders con entradas de audio reaccionan solos a lo que suena.
  - Los Materials de MadMapper de espectro (Spectrum, Radial Spectrum, Arcs, Particles, Fluid Noise, Wave Synth) y de onda (Waveform) ya se mueven.
  - El micrófono se enciende la primera vez que un shader pide audio. Esa vez iPadOS pregunta el permiso.
  - Con una interfaz de audio USB conectada, iPadOS la usa en lugar del micrófono.
  - En la sección "Audio" se ve por dónde entra y cuánto suena. Ahí está la ganancia, que se guarda con el show.
  - El espectro va de 30 Hz a 16 kHz, con más bandas en los graves. ATTACK, DECAY y RELEASE de MadMapper suavizan la subida, la caída del pico y la bajada.
- **Calor:** Mapiko baja la carga antes de que iPadOS frene el chip.
  - Desde que está tibio va paso a paso (ver "Calor en shows largos"). Con calor serio, además, los shaders bajan a 3/4
    de resolución, y con crítico a la mitad. El proyector sigue.
  - El panel y el modo show dicen qué está haciendo.
- **Memoria:** si iOS avisa que falta, Mapiko suelta las imágenes y videos que nadie usa y los shaders compilados que no se dibujan. Los avisos se cuentan en la sección "iPad".
- **Antes del show:** al entrar a modo show sale una lista.
  - Mapiko revisa solo el proyector, el cargador, la temperatura, el controlador MIDI (si hay asignaciones) y el permiso del audio.
  - Recuerda lo que solo tú puedes hacer: Acceso guiado (este sí lo revisa), No molestar, Bloqueo automático en Nunca y probar el show completo.
  - En modo show el iPad no se bloquea solo, aunque no haya proyector.

**Pruebas de salida de la Fase 5:**

1. **Recalibrar:** arma 10 cues con contenidos distintos. Mueve el proyector, reajusta las esquinas una vez y recorre los 10 cues: todos deben quedar alineados.
2. **Show con MIDI:** asigna GO, Atrás, Apagón, Congelar y una opacidad a un controlador. Corre los 10 cues completos solo con el controlador, con fundidos y al menos un cue que pase solo.
3. **Reanudar:** a la mitad del show, cierra la app desde el selector de apps y ábrela otra vez. Debe volver al mismo cue, en modo show.
4. **Audio:** pon Spectrum en una superficie y Waveform en otra, con música cerca del iPad. Deben moverse con la música; sube y baja la ganancia. Conecta una interfaz USB: "Entra por" debe cambiar a su nombre y seguir funcionando.
5. **Calor:** en la prueba de 30 minutos de la Fase 4, si la sección "iPad" llega a calor serio, el medidor del proyector debe seguir en 60 cuadros por segundo.

## Bitácora y pruebas de la Fase 6

La Fase 6 son pruebas en el iPad: las ocho del plan, las de caos y tres eventos reales. La hoja para llenar está en [`../pruebas/fase-6.md`](../pruebas/fase-6.md), con cómo correr cada una.

- **Bitácora:** Mapiko escribe un archivo de texto por día en Archivos > En mi iPad > Mapiko > Bitácora.
  - Anota solo cuándo se conecta y se desconecta el proyector, y cuánto tardó el primer cuadro (desde que se conectó y desde que se abrió la app).
  - También los cuadros perdidos y las pausas de la salida, el calor, los avisos de memoria, los guardados que fallaron, cada cue, apagón y congelado, y si la app se cerró sola la vez anterior.
  - Cada 10 minutos escribe una línea de "Salud": cuadros, calor, memoria libre, espacio libre y el cue actual.
  - "Anotar algo…" (en el panel y en el modo show) agrega una nota a mano con la hora.
- **iPad lleno:** si no se puede guardar, el panel avisa una vez con el espacio libre. Lo guardado antes queda intacto, porque cada guardado se escribe aparte y se cambia de un golpe.
- **Antes del show:** la lista también revisa que queden al menos 2 GB libres.

## Timeline (Fase 7, primera parte)

El Show Sequencer de MadMapper empieza aquí: timelines con keyframes, una pista de cues y marcadores. Viven en `show.json` con los cues y, como ellos, nunca guardan la geometría.

- **Abrir:** en la sección "Timelines" del panel, "Timeline nueva", o toca una para abrirla debajo del editor. Tocarla otra vez la cierra, y el proyector vuelve a lo que digan los cues.
- **Grabar:** enciende "Grabar" y mueve la opacidad de una superficie o un control de un shader.
  - Cada cambio pone un keyframe donde está la aguja roja; la pista se crea sola.
  - Si la pista es nueva y la aguja no está al principio, el valor de antes queda en el segundo 0.
  - Entrar a un cue no se graba.
  - Un fader MIDI asignado a una opacidad también graba.
- **Lo que tiene pista lo manda la timeline.** Mover ese control sin "Grabar" no cambia el proyector.
- **Editar:**
  - Arrastra la regla para mover la aguja. Doble toque en una pista pone un keyframe en ese segundo.
  - Arrastra un keyframe, una clave de cue o un marcador para moverlo en el tiempo.
  - Toca uno para cambiarlo abajo. A un keyframe se le cambia el valor y la interpolación hacia el siguiente: corte, lineal, bezier o curva automática.
  - La bezier sale y llega suave. En "Forma", uno de sus lados puede ir recto.
  - El nombre de una pista tiene un menú para silenciarla o borrarla.
- **Cues:** "Poner cue" pone el cue elegido en la aguja. Entra con su propio fundido desde el cue anterior de la pista.
- **Marcadores:** "Marcador" pone uno en la aguja. Tócalo para nombrarlo y decir qué hace al llegar:
  - seguir;
  - pausa hasta el GO (P/);
  - bucle al marcador anterior (L/);
  - ir a otro marcador (G/).

  "Ir" e "Ir y reproducir" llevan la aguja a él.
- **En el show:** con una timeline abierta, GO la reproduce y la sigue después de cada pausa.
  - En modo show el panel enseña dónde va y un botón por marcador.
  - Los cues con duración no pasan solos mientras haya timeline abierta: ella manda.
  - Congelar detiene el proyector, pero la timeline sigue corriendo, como en MadMapper.
  - La bitácora anota cuándo arranca, cada marcador y dónde se detiene.
- **Reanudar:** al abrir la app, la timeline abierta vuelve detenida donde se pausó por última vez.

**Pruebas de salida de esta parte:**

1. **Grabar:** graba un fundido de opacidad de 0 a 1 en 5 segundos y un control de un shader que sube y baja. Al reproducir, el proyector y la vista previa deben moverse igual.
2. **Interpolaciones:** cambia un keyframe a corte, lineal, bezier y curva. La línea naranja debe cambiar de forma, y el proyector debe moverse como ella.
3. **Cues en la timeline:** pon dos cues con contenidos distintos a los 0 y 10 segundos, con fundido de 2 segundos. Reproduce: el cambio debe fundir. Mueve el proyector, reajusta las esquinas y reproduce otra vez: todo alineado.
4. **Marcadores:** pon una pausa a los 5 segundos y un bucle a los 15. GO debe detenerse en 5. Otro GO sigue; al llegar a 15 regresa a 5 y repite de 5 a 15 sin parar. Llegar a un marcador por un salto no lo hace actuar, como en MadMapper.
5. **Reanudar:** pausa a la mitad, cierra la app y ábrela: la aguja debe seguir donde estaba.

## Pistas de audio (Fase 7, segunda parte)

- **Importar:** un audio (MP3, M4A, WAV, AIFF…) se importa con el mismo botón que los videos. No se pone en la superficie elegida; queda para las timelines.
- **Poner:** con una timeline abierta, "Poner audio" lo pone en la aguja. Si la timeline dura menos que la canción, se alarga.
- **Editar:** el bloque enseña la forma de onda.
  - Arrástralo para cambiar cuándo empieza.
  - Tócalo para cambiar su volumen y su ecualizador de cuatro bandas: graves (100 Hz), medios bajos (500 Hz), medios altos (2 kHz) y agudos (8 kHz), de -12 a +12 dB.
  - Su nombre tiene un menú para silenciarlo o quitarlo.
- **Suena con la aguja:** al reproducir, pausar, mover la aguja o saltar con un marcador, el audio se acomoda solo.
  - Si se desfasa más de 60 ms, se corrige.
  - Sale por donde iPadOS mande el sonido: el proyector, si va por HDMI, o la bocina del iPad.
- **Los shaders oyen la canción:** mientras suena el audio de la timeline, los shaders de espectro y de onda reaccionan a ella en lugar de al micrófono.

**Pruebas de salida de esta parte:**

1. **Sincronía:** pon una canción con golpes marcados y un keyframe de opacidad en un golpe. Reproduce desde el principio, desde la mitad y después de un bucle: el cambio debe caer en el golpe.
2. **Ecualizador:** baja los graves a -12 dB y súbelos a +12 mientras suena: se debe oír la diferencia sin cortes.
3. **Shaders:** con Spectrum en una superficie y el micrófono tapado, el espectro debe moverse con la canción.
4. **HDMI:** con el proyector conectado, la canción debe salir por sus bocinas (o por las que tenga conectadas).

## MIDI para todo (Fase 8, primera parte)

"Aprender MIDI" está en la sección "MIDI" del panel y del modo show. Con él encendido, todo lo que se puede manejar se vuelve un botón:

- los botones y los cues del modo show;
- la opacidad de la superficie elegida;
- cada control de sus shaders: los deslizadores, los interruptores, los menús y los botones. Un punto da un botón por eje y un color, uno por canal;
- los botones de la timeline: al principio, reproducir o pausar, y grabar;
- el "Ir" de cada marcador, que abre su timeline si hace falta.

Toca uno (se pone naranja) y mueve o aprieta el control MIDI. Abajo de la sección salen todas las asignaciones; desliza una a la izquierda para quitarla.

- **Perillas y faders** mueven el control entre su mínimo y su máximo. En un menú eligen entre sus opciones; en un interruptor, de la mitad para arriba es encendido.
- **Pads, teclas y botones** disparan al apretar.
- **Grabar en la timeline** también funciona con una perilla asignada.
- **Por controlador:** "Asignar solo al controlador que lo mandó" hace que lo que se aprenda desde ahí cuente solo para ese aparato. Así dos controladores con las mismas notas hacen cosas distintas. Sin eso, vale para cualquiera.

**Con el Oxygen Pro Mini:**

- Úsalo en modo Preset: el botón DAW/Preset debe estar apagado. En modo DAW manda mensajes de Mackie que Mapiko no usa.
- Los pads mandan notas y las perillas y el fader mandan CC; las teclas también sirven como botones.
- **Enciende "Asignar solo al controlador que lo mandó".** Cada perilla del Oxygen sale dos veces, por dos puertos y con números distintos. Por ejemplo, la perilla 5 sale como CC 14 por el puerto principal, y la perilla 3 sale también como CC 14 por el puerto DAW. Sin esa opción, asignar una perilla haría que la otra moviera lo mismo. (Visto el 11 de diciembre de 2026 en Windows: perillas = CC 33, 34, 35, 64, 14, 91, 73 y 7 por el puerto principal, y CC 12 a 15 y 22 a 25 por el puerto DAW; teclas y pads = notas en el canal 1.)
- Mapiko todavía no prende las luces de los pads. M-Audio no publica cómo se hace.

**Pruebas de salida de esta parte:**

1. **Shader:** asigna 4 perillas a 4 controles de un shader (al menos un color y un punto). Muévelas: el proyector debe cambiar sin saltos y sin trabarse.
2. **Botones:** asigna un pad a un botón "event" de un shader, otro a reproducir de la timeline y otro al "Ir" de un marcador. Cada pad debe hacer lo suyo una vez por golpe.
3. **Grabar:** con "Grabar" encendido y la timeline corriendo, mueve una perilla asignada. Al reproducir otra vez, el movimiento debe repetirse.
4. **Desconectar:** desconecta el Oxygen y vuélvelo a conectar. Las asignaciones deben seguir funcionando sin aprenderlas otra vez.

## Tempo y osciladores (Fase 8, segunda parte)

Están en la sección "Tempo y osciladores" del panel y del modo show.

- **Tempo:** con los botones + y −, con "Tap" (el punto naranja late en cada tiempo) o con una perilla MIDI, de 40 a 200. El tap y la perilla se asignan con "Aprender MIDI", como todo.
- **Reloj MIDI:** si un controlador o una computadora manda reloj MIDI, Mapiko toma su tempo y dice de quién es. Un "Start" pone el tiempo en 1. Si el reloj se detiene, el tempo se queda en el último.
- **Osciladores:** "Nuevo oscilador", luego "Elegir destino" y toca la opacidad de una superficie o un control de un shader. El oscilador lo mueve solo, como una perilla invisible:
  - forma: seno, triángulo, sierra, cuadrada o azar (un valor al azar por vuelta, con paso suave);
  - al tempo (una vuelta cada tantos tiempos) o en segundos;
  - fase, para que dos osciladores iguales se persigan;
  - desde y hasta: qué parte del rango del control recorre.
- Prender o apagar un oscilador también se asigna a un pad. Desliza un oscilador a la izquierda para borrarlo.
- Lo que mueve un oscilador no se guarda en el mapeo ni se graba en la timeline: al apagarlo, el control vuelve a su valor.

**Pruebas de salida de esta parte:**

1. **Tap:** asigna un pad del Oxygen a "Tap" y golpea al ritmo de una canción. El tempo debe quedar a un BPM de la canción y el punto naranja debe latir con ella.
2. **Oscilador:** pon un oscilador seno, al tempo, una vuelta cada 4 tiempos, sobre la opacidad de una superficie. Debe subir y bajar sin saltos, y llegar arriba cada 4 tiempos.
3. **Dos osciladores:** dos osciladores iguales sobre dos superficies, uno con fase 0% y otro con 50%. Deben alternarse.
4. **Reloj MIDI:** manda reloj desde una computadora (o una app de batería) a 128 BPM. Mapiko debe decir de quién es el reloj y marcar 128; al cambiar el tempo allá, debe seguirlo.
5. **Perilla de tempo:** asigna una perilla a "Tempo" y muévela. Los osciladores al tempo deben acelerarse o frenar sin brincar.

## Escenas, colores con la música y biblioteca de shaders

La app está en inglés. Lo de abajo usa los nombres que se ven en pantalla.

- **Escenas.** Cada escena es un mapeo completo: sus superficies, máscaras, shaders, efectos y colores. La tira
  de abajo las enseña con un croquis de sus superficies. Una está **al aire** (LIVE, en el proyector) y otra se
  **edita** (borde verde) en la vista previa. Tocar una escena la abre en el editor sin cambiar el proyector: así
  se prepara la siguiente sin que se vea. Mientras se edita la escena al aire, los cambios salen en vivo
  ("Changes show live").
- **Go Live** manda la escena editada al proyector con su transición. El monitor rojo de la izquierda
  (ON AIR) enseña siempre lo que está saliendo. Al tocar y dejar presionada una escena: Go Live, Duplicate,
  Rename, Transition In (Cut, Crossfade, Fade Through Black, Flash, Slide Left/Right/Up/Down), Duration,
  moverla y borrarla. La transición es la de la escena que entra.
- Los cues, la timeline y el MIDI mueven la escena editada; se ven en el proyector cuando la editada es la que
  está al aire. El deshacer es por escena: al cambiar de escena empieza de nuevo.
- **Tira de superficies.** Abajo de la vista previa están todas las superficies y máscaras de la escena: tocar
  una la elige sin tocar el lienzo, donde un toque la podía mover.
- **Color.** En Content, cada superficie tiene Hue Shift (gira el tono de lo que muestre: shader, video o foto)
  y Changes With: Kick, Snare, Hats, Bass, Melody o Level giran el tono hasta How Far It Turns. Las entradas de
  color de un shader también tienen el menú de audio: la señal les gira el tono hasta el color opuesto.
- **Galería.** Gallery (en Content) y Add Effect abren la galería en la columna de la derecha, sin tapar la vista
  previa. Se queda abierta para probar uno tras otro; Done la cierra. La de contenido va en pestañas: Shaders,
  Videos, Images y Paintings (abre en la del contenido de la superficie). Search filtra la pestaña por nombre,
  sin importar mayúsculas ni acentos. Cada pestaña trae sus favoritos hasta arriba. Abajo de la búsqueda, un
  botón por sección (Favorites, Shaders in This Show, My Shaders…) lleva a donde empieza; el de la sección que se
  ve va marcado. A la derecha, una barra que se toca y se arrastra para ir rápido a cualquier parte de la lista.
- **Rename.** Dejar presionada una tarjeta propia (video, imagen, pintura, shader del show o de My Shaders) >
  Rename. El archivo cambia de nombre y también todo lo que lo usa: superficies, escenas, cues, playlists, audio
  de la timeline, favoritos y lo que se puede deshacer. Un video o una imagen conserva su extensión. Ver
  `renombrarArchivo` en MapikoCore.
- **Favoritos.** La estrella de cada tarjeta (o dejarla presionada > Add to Favorites) la pone en Favorites, hasta
  arriba de la galería. Valen para cualquier show: un shader se guarda por nombre y un video o una imagen por su
  archivo.
- **Borrar.** Dejar presionada una tarjeta borra lo propio: un video o una imagen del show, un shader del show
  (Shaders in This Show; si está en My Shaders, ahí se queda) o uno de My Shaders. Las superficies que lo usaban
  se quedan en negro. Los que trae Mapiko no se borran.
- **My Shaders.** Lo que llega de Archivos (un .fs o la carpeta de un Material) se guarda también en
  Documentos/Shaders y aparece en My Shaders en cualquier show, hasta borrarlo (dejar presionado > Delete from
  My Shaders). Los shows que ya lo usan conservan su copia. La carpeta se ve en Archivos > En mi iPad > Mapiko >
  Shaders, así que también se pueden dejar ahí carpetas de Materials.
- **Versiones nuevas sin duplicar.** Un .zip o una carpeta se recorre entera: cada .fs es un shader y se guarda
  en My Shaders por el nombre de su .fs, en lugar de la versión que ya estaba (aunque estuviera en otra carpeta).
  Si el show ya usa ese shader, su copia del show se actualiza en el mismo lugar y las superficies lo siguen
  mostrando, ya con la versión nueva. Si el mismo shader viene dos veces en el zip (ISF y Material de
  MadMapper), se queda el Material. Los videos e imágenes sueltos del zip entran al show y reemplazan a los del
  mismo nombre de archivo.
- **Delete Duplicates.** Arriba de la galería: busca el mismo shader varias veces (por el nombre de su .fs) en My
  Shaders o en el show, y videos, imágenes o audios del show idénticos byte por byte aunque se llamen distinto.
  Enseña la lista y, al confirmar, deja una copia de cada uno: la que usa el show o la más nueva. Lo que el show
  usa (en cualquier escena, cue o timeline) no se borra.
- **Live Paint.** Paint (arriba) o Live Paint (en Content) abre un lienzo a pantalla completa con la forma de la
  superficie elegida; lo que se pinta sale por el proyector al momento. Ocho pinceles: Pen (con la presión del
  Pencil), Marker, Spray y Neon, y los que viven: Dashes (rayitas que marchan por la línea), Blood (tinta con
  grumos que hierven y gotas que escurren y caen), Double (dos líneas que tiemblan) y Particles (se desprenden de
  la línea y se apagan). Además goma, figuras (línea, rectángulo, elipse, triángulo, estrella; con relleno) y
  texto, todos con el pincel elegido. Cualquier trazo lleva un movimiento (Still, Boil, Wiggle, March, Pulse,
  Float), su velocidad, su fuerza y, si se quiere, una señal de la música que lo mueve y lo engorda; Apply Motion
  to Whole Painting se lo pone a todo. La pintura es contenido como un video: efectos, Random Effects, color y
  tono con la música van en Content. Se guarda en medios/pinturas/ y sale en la galería, en Paintings. Cómo se
  ve cada pincel en cada instante está en MapikoCore (Pintura.swift), probado en Windows; con
  `MAPIKO_VOLCADO=<carpeta> swift test --filter volcado` escribe cuadros en JSON para revisarlos.
- **Use as Mask.** En Content, cualquier superficie con contenido (shader, video, imagen, pintura, generador) se
  vuelve máscara de lo que tiene abajo en la lista: en Black & White el contenido se ve en gris y lo negro tapa,
  lo blanco deja pasar y lo gris deja pasar a medias; en Color (As Is) cada color deja pasar ese color. Invert
  Mask lo voltea. Fuera de la superficie, o donde el contenido es transparente, no tapa nada; la opacidad es
  qué tanto tapa. Lo casi negro y lo casi blanco (2 %) cuentan del todo, para que un video comprimido no deje
  fantasma. Los efectos, el color y el tono se aplican antes, así que la máscara también se mueve con la música.
  Es una mezcla más (multiplica lo de abajo), así que entra en los cues; la cuenta está en MapikoCore
  (`pasoDeMascara`) y en Render.metal.
- **Turn into a Mask / Turn into a Surface.** En Surfaces, en la forma de la elegida: un cuadro, triángulo,
  círculo o línea pasa a máscara con la misma orilla (esquinas, puntos agregados y asas; el círculo, con ocho
  puntos que lo calcan), y una máscara pasa a figura (de tres puntos, triángulo; de más, cuadro con sus cuatro
  esquinas en las orillas y los demás como puntos agregados). El contenido se queda guardado: al regresarla,
  vuelve con su shader o video. Un nombre de fábrica cambia ("Quad 3" a "Mask 3"); uno puesto a mano no.
- **Scale to Screen.** En Surfaces, en la forma de la elegida: la estira para que llene todo el cuadro del
  proyector. Un cuadro de cuatro esquinas queda justo en las cuatro esquinas; las demás formas (triángulo,
  círculo, máscara) se agrandan a lo ancho y a lo alto hasta tocar las orillas, con su malla y sus asas. Las
  líneas y las superficies con candado no cambian. Se deshace como todo.
- **Reacomodar arrastrando.** En la lista "On the Wall" de Surfaces: deja el dedo sobre una y arrástrala hacia
  arriba o hacia abajo. La de arriba de la lista es la que queda adelante. En la tira de superficies de abajo
  del lienzo es igual: deja el dedo sobre una y suéltala sobre otra para que tome su lugar (la de la izquierda
  es la de adelante).
- **Round Corners.** Cuadros, triángulos y máscaras: de 0 a 1, cada esquina dura se vuelve un arco que llega
  hasta la mitad del más corto de sus dos lados (en 1, un cuadro queda en píldora). Las esquinas de una figura
  no se mueven (dan la perspectiva): la orilla redondeada se dibuja en una textura del lienzo y recorta el
  contenido. Con malla de ajuste no se puede. La cuenta está en MapikoCore (Redondeo.swift), probada en Windows.
- Los 60 Materials de Entropy (shaders/build/madmapper) pasan completos por el traductor de Mapiko a Metal.
  Prueba: `MAPIKO_MATERIALES=<carpeta con Libraries y Materials> swift test --filter materialesDeMadMapper`.

## Girar, escalar, encuadrar y que corra fluido

- **Manijas:** la superficie elegida trae una manija arriba (flecha curva) que la gira, con imán cada 15°, y otra
  abajo a la derecha (flecha diagonal) que la agranda o achica sin deformarla. Giran y crecen alrededor de su
  centro, con su grupo. Con **dos dedos sobre la superficie elegida** se gira, se escala y se mueve a la vez;
  fuera de ella, dos dedos siguen moviendo y acercando el lienzo.
- **Fit in Shape** (pestaña Content): Fill la llena sin deformar el contenido, Fit lo enseña entero, Stretch lo
  estira a la forma (lo de antes). Además Zoom, Move y Rotate del contenido dentro de la figura.
- Un shader se dibuja del tamaño de la superficie misma (no del cuadro que la encierra), así una figura girada
  no lo estira.
- **Fluidez:** si la GPU no alcanza (shaders 3D pesados), los shaders bajan de resolución por pasos (hasta 35 %)
  y suben cuando sobra; queda anotado en la bitácora. Una pantalla con dos cuadros pendientes se salta uno en vez
  de esperar, para que la app nunca se trabe.
- **Velocidad de cada slider:** el botón de curva junto al de audio pone cuánto tarda en subir (Rise) y en bajar
  (Fall) cada slider de shader.
- **Loop de cada slider:** el botón de flechas en círculo junto a cada slider de shader lo mueve solo, sin música:
  Up & Down, Up (y vuelve a empezar), Down, Smooth Wave, Jump High/Low o Random; al tempo o en segundos; From y To
  dicen hasta dónde va. Es un oscilador (también sale en Tempo & Oscillators). Con "Learn MIDI", cada slider con
  loop ofrece "Loop On/Off" para un pad y "Loop Speed" para una perilla del Oxygen.
- **Motion Presets** (arriba de los sliders de cada shader): Smart Mix (cada slider con el sonido que le queda
  por su nombre: tamaño y brillo con el kick, detalle con los hats, ondas con el snare, color con la melodía,
  giro con el volumen), Smooth Random (otro reparto cada vez, suave), Punchy, Breathe (loops lentos sin música)
  y Clear All Motion. No tocan los maestros (intensidad, blackout, piso), las respuestas de audio, la posición
  ni los que cambian de figura. "Save Current Setup as Preset…" guarda los tuyos en Documents/Motion Presets.json;
  sirven en cualquier shader con sliders del mismo nombre.
- **Music Amount** (en el botón de curva de cada slider): cuánto del camino hasta el máximo lo lleva la música.

## Calor en shows largos: Modo Frío, Preview y shaders pesados

- **Temperatura:** iPadOS no les da los grados a las apps, solo cuatro niveles: normal, warm, serious y critical. El
  termómetro de la barra cambia de color con el nivel y una flecha dice si el último cambio fue a más calor o a menos.
  En la sección iPad del panel dice el nivel, desde qué hora y si se está calentando o enfriando.

- **Cool Mode** (copo de nieve, arriba a la derecha): todo sale a 30 cuadros por segundo y los shaders pueden
  ocupar 28 % de la GPU en vez de 50 %. Se queda prendido entre sesiones. Ver `Vigilante.modoFrio`.
- **Heat Saver** (en Content, para una superficie con shader o con efectos): Light dibuja el shader a ½ del
  tamaño y 30 fps, Strong a ⅓ y 20 fps, Max a ¼ y 15 fps; MetalFX lo agranda y la proyección sigue a su
  frecuencia. Max es más o menos 1/64 del trabajo. Para los shaders 3D pesados. Ver `Ahorro`.
- **Preview** (ojo, arriba a la derecha, también en modo Show): apaga el contenido en la pantalla del iPad,
  incluido el monitor ON AIR. Los controles siguen funcionando y el proyector sigue igual.
- **Control de calor, siempre encendido.** iPadOS solo dice cuatro niveles (normal, tibio, serio, crítico) y tarda en
  decirlos, así que Mapiko no espera al serio: desde tibio baja un paso, y si en 3 minutos no se enfría, otro; con
  calor serio va directo al quinto. Son
  seis: menos GPU para los shaders (50, 40, 32, 28, 20 y 12 %), luego los shaders a 30 cuadros, luego el proyector a
  30 y la vista previa más lenta hasta detenerse. Al enfriarse sube de a uno, y si vuelve a calentarse espera más
  antes de intentarlo otra vez. Cool Mode empieza en el cuarto paso.
- **Shaders pesados:** cada shader va en su propio paquete de GPU (`Motor.medido`), así se mide lo que cuesta
  él solo, normalizado a 1920×1080 y 60 cps. Más de 40 % es *Heavy* y más de 130 % *Very Heavy*. Sale en la
  galería (etiqueta en la miniatura), en los controles del shader y en la Bitácora. Se guarda por nombre de
  archivo; un shader se mide la primera vez que se usa.
- **La pantalla del iPad** se baja sola en modo show, con proyector, tibio o en Cool Mode, después de un minuto sin
  tocarla. Un toque la regresa.
- **Prueba larga:** Cool Mode encendido, brillo del iPad bajo, sin funda y sin apoyarlo en tela; el show real, dos
  horas. En System Status se ven "GPU in Use" y "Heat Control"; la bitácora anota cada paso ("Heat control: step…") y
  cada 10 minutos una línea "Health" con la GPU, el calor y los cuadros perdidos. Si se queda en un mismo paso, llegó
  a su equilibrio: así puede seguir horas.

## En vivo con el Oxygen: escenas, videos y playlists

Todo esto se asigna con MIDI Learn (prender, tocar el control, mover la perilla o apretar el pad).

- **Escenas:** cada escena (en MIDI Learn, tócala en la tira de abajo), y **siguiente / anterior** con los botones
  ◀ ▶ abajo de "Go Live". Si el editor estaba en la escena al aire, se va con la nueva: las perillas siguen
  moviendo lo que está saliendo (`Proyecto.ponerAlAire`). Si estabas preparando otra escena, esa se queda.
- **Videos** (sección "Video" del panel de la superficie, y en modo show una por superficie con video):
  - Botones: anterior, atrasar 10 s, pausa, adelantar 10 s, siguiente. "Anterior" con el video ya avanzado
    primero lo regresa al principio.
  - **Position** (perilla): recorre el video de principio a fin. **Speed** (perilla): de ¼× a 4×, 1× a la mitad.
  - **When It Ends:** Loop, Next (siguiente de la playlist), Random (otro al azar) o Stop (último cuadro).
  - **Video Look** ("Add Video Look" en la sección Video): un efecto que va hasta abajo de los demás, con todo lo
    de tocar un video en vivo. Como cualquier efecto, cada slider va con un sonido (kick, snare, hats, bass,
    melody, level), con su loop o con MIDI, y los Motion Presets (Smart Mix, Punchy, Breathe…) lo arman de un
    toque para empezar de ahí.
    - Playback: Speed (0 a 2×; multiplica la Speed de arriba; en 0 se congela) y Scratch, la dirección como un
      disco de DJ: hasta la izquierda va hacia adelante, a la mitad se queda quieto y hasta la derecha va hacia
      atrás. Estos dos mueven el reproductor mismo, con su música y su respuesta (sube y baja a su paso). Los
      Motion Presets lo tratan como disco: Smart Mix y Punchy lo regresan con cada kick y lo sueltan, Breathe lo
      lleva y lo trae entero despacio. Hacia atrás, al llegar al principio se repite desde el final o sigue con
      la playlist; un video que no se puede tocar hacia atrás se queda quieto. La velocidad va de a décimas.
    - Size: Zoom (¼ a 2×), Tilt (±45°), Flip Left–Right, Flip Up–Down y Outside the Video (See Through,
      Repeat o Mirror, para cuando el video queda más chico que la superficie).
    - Position: Left–Right y Down–Up. Los Motion Presets no la mueven.
    - Color: Hue, Saturation, Brightness y Contrast.
    - Warp: Amount, Style (Waves, Ripple o Twist), Wave Count y Speed.
    - Sirve también sobre una imagen, un shader o una pintura (sin Speed ni Scratch).
  - **Playlist:** "Add Video to Playlist"; tocar uno lo pone ya; dejarlo presionado para subirlo, bajarlo o
    quitarlo. El video de la superficie es el de inicio.
  - Las superficies de una escena que empiezan con el mismo video comparten reproductor (los recortes siguen en
    sincronía). Lo que va sonando no se guarda: al abrir la app empieza otra vez del video de inicio.
- **Por superficie:** Hue, Tint y Zoom con perilla (también como destino de un loop), y mostrar/esconder con un
  pad (modo show, "Show or Hide").
- **Calor:** Cool Mode y la vista previa del iPad con un pad (modo show, sección "Heat").
- **Respaldo por calor:** ten una escena con una playlist de videos. Si el iPad se calienta con los shaders,
  mándala al aire con su pad, deja que baje la temperatura y regresa a la de shaders.

## Cámara: quien baila hecho de luz

Una cámara apuntada a quien baila y la proyección que le responde. La cámara se enciende sola cuando un shader la
pide y se apaga si en 8 segundos ninguno la usa (`Camara.swift`).

- **Qué cámara:** una cámara USB (la Logitech Brio 500) conectada al iPad; si no hay, la de atrás del iPad. Al
  conectar o quitar la Brio se vuelve a escoger sola. La Brio va en un hub USB-C que tenga HDMI (proyector), un
  puerto USB y carga: el iPad tiene un solo puerto. Para ponerla cerca del escenario, una extensión USB activa.
- **La silueta:** Vision (`VNGeneratePersonSegmentationRequest`) separa a las personas del fondo, aunque les caiga
  la proyección encima. Necesita algo de luz: en oscuridad total no las encuentra. Con calor o en Modo Frío
  va a 30 por segundo; en Modo Frío, además, con la calidad rápida.
- **Precisión para baile:** la cámara va a 720p y 60 cuadros por segundo si puede (la Brio sí). Vision también
  saca la pose (`VNDetectHumanBodyPoseRequest`); brazos, antebrazos, manos, piernas y pies se rellenan con
  cápsulas del grueso de cada extremidad donde la silueta se quedó corta, así un brazo rápido no desaparece. Solo
  si la silueta sí encontró el torso de esa persona. Lo que aparece entra de golpe y lo que se va baja en dos
  cuadros (sin parpadeo ni retraso). En los shaders la silueta se corta a la mitad (`smoothstep(0.3, 0.7)`): la
  orilla sale nítida y redonda en vez de borrosa.
- **Dedos y orilla al centímetro:** Vision también saca las manos (`VNDetectHumanHandPoseRequest`, hasta cuatro
  manos, 21 puntos cada una) y cada dedo se rellena como una cápsula de su grueso, solo si la muñeca cae en la
  silueta. Luego un filtro guiado en la GPU (`Silueta.metal`) pasa la silueta chica de Vision al tamaño de la cámara
  (1280 × 720) siguiendo las orillas de la imagen: entre los dedos, el pelo y el contorno sale lo que la cámara ve,
  no un borrón. Lo pesado corre en la silueta chica: cuesta menos de medio milisegundo. En Modo Frío no se afina la
  orilla y las manos se buscan la mitad de las veces.
- **De dónde sale la silueta** ("Silhouette From", en los cuatro incluidos, con "Threshold" para el corte):
  - **Person:** la IA de arriba. Funciona con luz normal y aunque les caiga la proyección.
  - **Bright UV:** lo que brilla, para un traje fluorescente con luz negra en un cuarto oscuro. Mejor con UV de
    365 nm que de 395 (esa se ve morada y alumbra todo).
  - **Dark Backlight:** lo oscuro, para alguien a contraluz frente a una tela o pared iluminada por detrás. Todo lo
    oscuro cuenta como persona: el fondo que ve la cámara tiene que estar claro.
  - Con Bright UV y Dark Backlight la IA no corre (calienta menos). En esos dos, que la cámara no vea la
    proyección: su luz (o sus partes oscuras) se confunden con la persona. El cambio de opción recompila el shader,
    tarda un momento.
- **En los shaders:** una entrada `image` llamada `camera` recibe lo que ve la cámara, y una llamada `cameraMask`
  la silueta (blanco donde hay alguien). Sin cámara llegan en negro. Cualquier ISF puede usarlas.
- **Los incluidos** (categoría Camera, todos 2D y ligeros):
  - **Body Pixels:** la persona hecha de pixeles de luz, amarillos al centro y rojos en la orilla, con estela que
    se apaga en morado; laten con la música. Pixel Size, Trail, Roundness, Gap, Colors (Fire, Ice, Neon, White).
  - **Body Particles:** partículas de verdad, cada una con su lugar, velocidad y vida (una rejilla de casillas de
    4 × 4 puntos; cada casilla busca la partícula que le cae, hasta 3 casillas de distancia). Salen del cuerpo
    (From Body), de su orilla (From Outline) y de lo que se mueve (From Movement), con el impulso del movimiento
    (Follow Movement, calculado por el flujo de la silueta). El aire las lleva (Swirl, Rise, Air). Las recién
    nacidas brillan más y la orilla del cuerpo va fina (Outline), así la figura de ahora siempre se lee. Spread,
    Life (s), Particle Size, Tail, Colors, Music Pulse.
    - **Encima de otra cosa:** con See Through (prendido de fábrica) el fondo es transparente; puesta arriba en
      la lista, las partículas se suman como luz sobre el shader o video de abajo, con la mezcla Normal. Contrast
      le pone a cada una una orilla oscura de un punto para que resalte sobre un fondo con mucho color.
    - **Ligero:** cinco pases y solo el último del tamaño completo, sin texturas de estela de tamaño completo. En
      una prueba a 1920 × 1080 tardó 1.1 ms por cuadro contra 2.8 de la versión anterior.
  - **Body Echo:** la silueta en neón con ecos que se alejan y cambian de color.
  - **Camera:** la imagen de la cámara con la silueta encima, para apuntarla y alinear. "Only People" proyecta
    solo a las personas, con lo demás transparente.
- **Sin cuadro negro:** Body Pixels, Body Particles y Body Echo dejan transparente todo lo que no brilla, así que
  se ponen arriba de otro shader o video y solo se ven la figura y sus partículas. Los shaders que usan la cámara
  no pasan por el agrandado de MetalFX (Heat Saver), que no respeta la transparencia; se dibujan a su tamaño.
- **Alinear:** todos traen Camera Zoom y Camera Position, y "Mirror Camera" en su panel (voltea de lado a lado:
  con la cámara de frente a quien baila y la proyección detrás, la silueta se mueve hacia el mismo lado). Lo más
  fácil es proyectar en la pared o pantalla detrás o al lado de quien baila. Para caerle encima del cuerpo, la
  cámara va junto al lente del proyector y se ajusta con Zoom y Position.
- Todos los deslizadores se asignan al Oxygen con MIDI Learn, como cualquier shader.

## AI Map: la cámara mapea por ti

En Surfaces, el botón lima **AI Map** (junto a las formas). La cámara (la Brio o la del iPad) encuentra las piezas y
Mapiko les pone superficies ya acomodadas, con la rejilla de alineación puesta para revisar y todas en el grupo
"AI Map" (Undo las quita todas). Todo corre en el iPad con Vision: no hace falta internet ni una clave de Claude.

- **Scan with the Projector** (lo preciso): el proyector ilumina todo en blanco para la foto y luego echa franjas en
  código Gray, 8 bits de columnas y 8 de filas, cada patrón con su inverso (32 cuadros, unos 12 segundos, con la
  exposición de la cámara fija). De cada punto de la cámara sale qué columna y qué fila del proyector le cae: la
  cámara no tiene que estar en el lente. Cada esquina y cada punto de una orilla se pasa al proyector ajustando un
  plano a sus vecinos (más fino que una franja: en las pruebas, menos de un pixel con franjas de 7.5), y en la
  orilla de un objeto solo cuentan los vecinos de adentro (los de la pared de atrás caen en otro lugar).
  La matemática está en `MapikoCore/Escaneo.swift`, con sus pruebas.
- **From a Photo Only:** al instante, pero la cámara tiene que estar en el lente del proyector, viendo igual.
- **Qué encuentra:** rectángulos (marcos, cuadros, ventanas, pantallas, caras de cajas) como cuadros con sus cuatro
  esquinas en perspectiva; y objetos sueltos de cualquier forma como un cuadro recortado a su orilla. Ese recorte
  (`Superficie.figura`) va en coordenadas del cuadro: si mueves o deformas el cuadro, la figura lo sigue.
  "Remove the AI Cutout" lo quita. No toma la pared entera ni la proyección misma.
- Mejor en un cuarto oscuro, sin nadie moviéndose. Si la cámara no ve la luz del proyector, lo dice.
- **Every Piece** (el interruptor de arriba): en vez de marcos y objetos, cada libro de un librero, cada ladrillo o
  cada azulejo es su propia superficie. La foto se parte por sus orillas de color; las letras de un lomo también son
  orillas, así que los pedazos vecinos del mismo color que juntos siguen siendo una tira del mismo grueso se juntan
  (dos libros iguales apilados no). A cada pieza se le ajusta un rectángulo girado. Salen todas elegidas y con One
  Picture: el shader o video que se toque pasa por todas como una sola imagen. Cada AI Map va a su propio grupo
  ("AI Map", "AI Map 2"…). En `MapikoCore/Piezas.swift`, con pruebas de un librero sintético.

## Lo mismo en varias superficies, sincronizado

En Content, con la superficie que ya tiene el shader o el video: **Put on More Surfaces**. Se palomean las demás (o
Select All) y se elige cómo se ve:

- **Same on Each:** cada una muestra la imagen completa, todas en el mismo cuadro.
- **One Picture:** una sola imagen grande pasa por todas y cada una enseña la parte donde está. No hace falta grupo.

Quedan vinculadas (el eslabón en la tira de abajo): contenido, sliders, sonidos, efectos, colores y presets que se
cambien en una cambian en todas, también con MIDI, loops, timeline y cues. Opacidad, mezcla, recorte y Fit son de cada
una. **Surfaces…** agrega o quita superficies y **Unlink** suelta una o todas. Un cue recuerda si estaban vinculadas.
El shader se dibuja una sola vez para todas: diez superficies vinculadas calientan casi como una. En Same on Each, ese
dibujo tiene las proporciones de la más grande; las demás lo llenan recortando, sin estirarlo. El modelo está en
`MapikoCore/Vinculos.swift`.

## One Picture: una sola imagen sobre muchas superficies

En Arrange, con la superficie en un grupo: **One Picture Across the Group**. El contenido de todas las del grupo se
ve como una sola imagen extendida sobre el rectángulo del lienzo que cubren juntas, en el lugar donde cae cada una
(como proyectar de frente sobre todas). Un shader se dibuja **una sola vez** para todo el grupo, del tamaño de esa
zona, con los valores y efectos de la primera: 300 libros cuestan lo mismo que uno. Mover un control del shader lo
mueve en todas. Con videos e imágenes también funciona (cada superficie lee su parte).

## Create a Shader with Claude

En el contenido de la superficie, **Create a Shader with Claude**: se describe con palabras y Claude (Opus 5.5, por
la API) escribe un shader ISF a la medida. Con One Picture, Claude recibe dónde cae cada pieza dentro de la imagen
(hasta 300), para hacer cosas como "cada lomo un pixel". Sabe usar las señales de la música (kick, snare…), la
cámara y pases con memoria para juegos con botones o pads MIDI. Antes de ponerlo, el iPad lo compila con el mismo
compilador de siempre; si falla, Claude recibe el error y lo corrige (hasta tres intentos). Queda en My Shaders.
La llave de la API la escribe quien usa la app: se guarda en el llavero del iPad y solo viaja a Anthropic.
