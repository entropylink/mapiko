# Pruebas de la Fase 6

Son las ocho pruebas de "Cómo sabremos que funciona perfectamente" del plan, más las de caos y tus tres eventos. Basta con llenar los huecos.

Mapiko anota casi todo solo en la bitácora: Archivos > En mi iPad > Mapiko > Bitácora, un archivo por día. Anota:

- cuándo se conecta y se desconecta el proyector, y cuánto tardó el primer cuadro;
- los cuadros perdidos y las pausas de la salida;
- el calor, los avisos de memoria y los guardados que fallaron;
- cada cue, apagón y congelado;
- si la app se cerró sola;
- cada 10 minutos, una línea de "Salud" con cuadros, calor, memoria libre, espacio libre y el cue actual.

Durante una prueba o un evento, "Anotar algo…" (en el panel y en el modo show) agrega una nota con la hora. Al terminar, copia aquí las líneas que importan.

**iPadOS:**
**Versión de Mapiko** (primera línea de la bitácora del día):
**Hub o adaptador:**

## Las ocho pruebas

### 1. Resistencia

8 horas de salida a 1080p60 con 4 videos HEVC de 1080p, conectado a corriente, sin un solo cuadro perdido.

Pon los 4 videos en 4 superficies y toca "Reiniciar el contador" en la sección "Medidor" antes de empezar. Al final, la última línea de "Salud" dice los cuadros perdidos desde ese momento.

- Hora de inicio y de fin:
- Cuadros perdidos (de la última línea de "Salud"):
- Pausas:
- Calor más alto que anotó la bitácora:
- Memoria libre al principio y al final:
- ¿Pasa? (sí / no):

### 2. Salida limpia

Borde de 1 pixel visible completo en el proyector; nunca aparece interfaz en la proyección. El borde es el del "Patrón de prueba", en la sección "Salida".

- ¿Se ve el borde completo en los cuatro lados?:
- ¿Apareció alguna vez algo de la interfaz del iPad en la pared? (en el modo show, al abrir menús, al importar):
- ¿Pasa?:

### 3. Desconexión

Desconecta y reconecta el hub 20 veces seguidas. La app no debe tronar y la imagen debe volver sola en menos de 3 segundos.

Cada reconexión deja en la bitácora "Primer cuadro en el proyector: X s después de conectarlo". El tiempo que cuenta es el de la pared: desde que el iPad ve el proyector, que puede tardar más que el cable.

- Las 20 líneas de "Primer cuadro" (o la más lenta):
- ¿Alguna vez no volvió sola?:
- ¿Tronó? (la bitácora diría "la app se cerró sola"):
- ¿Pasa?:

### 4. Pérdida de datos

Mata la app 50 veces en momentos al azar mientras editas. Para matarla, sube el dedo desde abajo y avienta Mapiko hacia arriba, a la mitad de un arrastre, justo después de soltar una esquina, al importar, al guardar un cue…

El proyecto debe abrir siempre. Lo más que se puede perder es el último gesto: un arrastre que no se había soltado.

- Veces:
- ¿Abrió siempre?:
- ¿Qué se perdió, la peor vez?:
- ¿Pasa?:

### 5. Recalibrar

Mueve el proyector, reajusta las esquinas una vez y recorre todos los cues: deben quedar alineados sin tocarlos. Es la misma de la Fase 5, con 10 cues.

- ¿Pasa?:

### 6. Primer uso

Tres personas que no conocen la app mapean una caja en menos de 5 minutos sin ayuda. Que lo hagan con el proyector ya conectado; tú solo cronometras y no dices nada.

| Persona | Minutos | Dónde se atoró |
|---|---|---|
| 1 | | |
| 2 | | |
| 3 | | |

- ¿Pasa?:

### 7. Reanudar

Apaga y enciende el iPad. Al abrir la app, el último show debe estar en el proyector en menos de 10 segundos.

La bitácora anota "X s después de abrir la app". Ese tiempo no cuenta lo que tarda iPadOS en lanzar la app; cronometra también desde que tocas el ícono.

- Segundos con cronómetro:
- Segundos según la bitácora:
- ¿Volvió al mismo cue y al modo show?:
- ¿Pasa?:

### 8. Calor

En la prueba de resistencia el iPad no debe llegar al estado térmico "serio". Si llega, la app baja carga antes de perder cuadros: pausa la vista previa y baja la resolución de los shaders.

- Calor más alto (de la prueba 1):
- Si llegó a "serio": ¿hubo cuadros perdidos después de esa línea?:
- ¿Pasa?:

## Pruebas de caos

Lo que puede pasar en un evento.

| Prueba | Qué hacer | Qué debe pasar | Qué pasó |
|---|---|---|---|
| Jalar el hub | En modo show, a la mitad de un fundido, desconecta el hub y vuelve a conectarlo | El show sigue en el mismo cue; la imagen vuelve sola | |
| Jalar el controlador MIDI | Desconéctalo y conéctalo en modo show | "Controladores conectados" baja y sube; los controles vuelven a funcionar sin asignarlos otra vez | |
| Jalar la interfaz de audio | Con un shader de espectro, desconecta la interfaz USB | El audio pasa al micrófono del iPad y sigue moviéndose | |
| Almacenamiento lleno | Llena el iPad con videos hasta que queden menos de 200 MB y edita | Sale el aviso "No se pudo guardar"; al liberar espacio vuelve a guardar; el proyecto nunca queda roto | |
| Memoria baja | Abre otras apps pesadas (Cámara, juegos) con Mapiko en pantalla dividida o cambiando rápido | La bitácora anota el aviso de memoria y la salida sigue | |
| Cuarto caliente | Corre la prueba de resistencia sin ventilación o al sol indirecto | La bitácora anota el calor y lo que hizo Mapiko; la salida no pierde cuadros | |
| Toques accidentales | En modo show, toca y arrastra sobre el editor | Nada se mueve | |

## Con el Oxygen Pro Mini (antes de congelar)

En modo Preset, con "Map only to the controller that sent it" prendido. Asigna y prueba:

| Qué | Cómo se asigna | Qué debe pasar | ¿Pasa? |
|---|---|---|---|
| Escena directa | MIDI Learn, tocar la escena en la tira, apretar un pad | El pad la manda al aire con su transición | |
| Siguiente / anterior escena | ◀ ▶ abajo de "Go Live" | Recorren las escenas y dan la vuelta | |
| Perillas siguen la escena | Con el editor en la escena al aire, cambia de escena con un pad | Las perillas de sliders mueven la escena nueva | |
| Video: botones | Sección "Video": anterior, ±10 s, pausa, siguiente | Cada pad hace lo suyo una vez por golpe | |
| Video: posición | Perilla en "Position" | Recorre el video sin trabarse | |
| Video: velocidad | Perilla en "Speed" | ¼× a 4×, 1× con la perilla a la mitad | |
| Playlist | 3 videos, When It Ends = Next, luego Random | Al acabar pasa al siguiente / a otro | |
| Hue, Tint, Zoom | Tocar su deslizador en el panel | La perilla los mueve en vivo | |
| Mostrar/esconder | Modo show, "Show or Hide" | El pad esconde y enseña la superficie | |
| Cool Mode y Preview | Modo show, "Heat" | El pad los prende y apaga | |
| Respaldo por calor | Escena de playlist con su pad | Con la escena de videos la Bitácora baja de "serious" | |

## Con la cámara (Brio 500)

La Brio en el hub USB-C junto con el HDMI del proyector. Alguien bailando frente a ella.

| Qué | Cómo | Qué debe pasar | ¿Pasa? |
|---|---|---|---|
| Permiso | Primer shader de cámara | iPadOS pide la cámara una vez; la Bitácora dice "Camera: Brio 500." | |
| Apuntar | Shader "Camera" | Se ve lo que ve la Brio y la silueta verde encima de la persona | |
| Espejo | "Mirror Camera" | La silueta se mueve hacia el mismo lado que la persona | |
| Body Pixels | Bailar | Pixeles amarillos al centro, rojos en la orilla, estela morada; laten con la música | |
| Body Particles | Bailar y quedarse quieto | Sale más polvo al moverse; quieto, casi nada | |
| Body Echo | Bailar | Contorno de neón con ecos | |
| Bright UV | Traje fluorescente, luz negra, "Silhouette From" = Bright UV | El traje sale limpio; ajustar Threshold con perilla | |
| Dark Backlight | Persona a contraluz frente a tela iluminada, Dark Backlight | La silueta sale limpia; la Bitácora no dice nada de IA | |
| Con poca luz | Bajar la luz del lugar | Anotar con cuánta luz deja de encontrar a la persona | |
| Hub | La Brio en el hub, Camera > "Look for Cameras Again" | El menú Camera la enseña como "(USB)"; la Bitácora dice qué cámaras ve el iPad | |
| Hub vs. directo | Si no aparece: la Brio directo al iPad, y en FaceTime | Si en FaceTime tampoco sale, es el hub o su puerto; si sí, es Mapiko | |
| Desconectar | Quitar y poner la Brio | Pasa a la cámara del iPad y regresa a la Brio sola | |
| Apagado solo | Escena sin shaders de cámara, 10 s | La Bitácora dice "Camera off" | |
| Calor | 30 min con Body Pixels | Anotar el estado de calor de la Bitácora | |

## Efectos en video

| Prueba | Cómo | Debe pasar | Resultado |
|---|---|---|---|
| Random Effects | Un video, tocar el dado 10 veces con música | Cada vez otra combinación de 1 a 3 efectos, y se mueve con la música | |
| Pila | Glitch + Mirror + Hue Cycle; Up y Down | Se ven los tres; al reordenar cambia el resultado | |
| Pila con MIDI | Asignar un slider del segundo efecto a una perilla, quitar el primero | La perilla sigue moviendo el mismo slider | |
| Show viejo | Abrir un show guardado antes con un efecto | Abre con su efecto y sus valores | |
| Strobe | Strobe, Motion Presets > Punchy | Destella con el kick, no se queda blanco | |
| Tunnel y Echo Trails | 5 min cada uno | Sin parpadeos ni manchas que crezcan | |
| Mix | Master › Mix a la mitad | Mitad video limpio, mitad efecto | |
| Termómetro | Ver la barra al calentarse y al enfriarse | Cambia de color y la flecha apunta hacia donde va | |

## Tres eventos reales

Al terminar cada uno, copia de la bitácora las notas y las fallas.

| Fecha | Evento | ¿Dependió de la laptop? | Fallas o estorbos |
|---|---|---|---|
| | | | |
| | | | |
| | | | |

**Criterio de salida:** las ocho pruebas pasan y los tres eventos salieron sin depender de la laptop.
