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

## Las pruebas de la Fase 0

En el panel, pon "Salida" en "Patrón de prueba".

Conecta el hub al proyector por HDMI y a la corriente, y abre la app.

1. **Salida limpia.** El proyector debe mostrar el patrón con el borde blanco completo en los cuatro lados. Si falta un lado, apaga el sobrebarrido (overscan) en el menú del Epson. Anota los "Modos que ofrece".
2. **Si el proyector muestra la pantalla del iPad** en vez del patrón, activa la duplicación de pantalla en Ajustes > Pantalla y brillo y vuelve a abrir la app.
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

## El editor (Fase 3)

- **Elegir y mover:**
  - Toca una superficie para elegirla. Arrastra sus esquinas, o arrástrala desde adentro para moverla entera.
  - Tocar fuera de todas quita la elección.
  - Si la superficie tiene malla, sus puntos también se arrastran.
- **Afinar:** las flechas de abajo empujan el punto elegido 1 pixel del proyector por toque, o 10 con "×10". Si no hay punto elegido, mueven la superficie entera. Con teclado, sirven las flechas, y Mayús empuja 10.
- **Esquinas soldadas:** dos esquinas que caen en el mismo lugar se mueven juntas. Al soltar una cerca de otra, se pega. Se apaga con "Soldar esquinas".
- **Deshacer y rehacer:** con los botones de abajo, o con ⌘Z y ⌘⇧Z en un teclado. Varios empujes seguidos cuentan como un solo paso.
- **La lista "Superficies":**
  - "Agregar" pone un cuadro, un triángulo, un círculo, una línea o una máscara.
  - El ojo oculta una superficie y el candado evita moverla por accidente.
  - En "Superficie elegida" se cambian el contenido, la malla de ajuste (3×3 a 8×8), el borde difuminado, el nombre y el orden. También ahí se duplica o se borra.
- **Medios:** cada archivo importado queda en la lista de contenidos y se puede poner en varias superficies. Los videos que ninguna superficie visible usa se pausan solos.
- **Vista previa:** "Ver el contenido en el iPad" se puede apagar para ahorrar batería durante un show.
- **Lupa:** mientras arrastras un punto, arriba del dedo aparece lo que tapa, cuatro veces más grande, con una cruz en el lugar exacto.
- **Línea:** se mueve por sus dos extremos; el grosor se cambia de pixel en pixel en "Superficie elegida". El contenido corre a lo largo.
- **Máscara:** tapa de negro lo que tiene abajo en la lista (lo de arriba no). Sus puntos se arrastran como esquinas y la curva pasa por todos.
  - Toca un punto para agregar otro junto a él, quitarlo o volverlo pico (esquina dura, dibujado como cuadro).
  - "Tapa" elige entre lo de adentro y lo de afuera.
  - "Borde" difumina la orilla.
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
