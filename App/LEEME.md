# App del iPad

Mapea una superficie: en el iPad mueves sus cuatro esquinas sobre el cuadro del proyector, y el proyector dibuja con perspectiva exacta lo que elijas, sea la rejilla de alineación, blanco, una imagen o un video en bucle. Además conserva el patrón de prueba de la Fase 0: borde de 1 pixel, rejilla cada 120 pixeles, cruz al centro, la resolución real y un cuadro verde que da una vuelta cada 4 segundos. El panel del iPad muestra lo que el sistema dice de la salida, el medidor de cuadros, la temperatura y si hay texturas BC.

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

1. Pon una caja frente al proyector. En el panel elige "Salida: Mapeo" y "Rejilla de alineación".
2. Arrastra las cuatro esquinas hasta que el borde blanco caiga en las orillas de una cara de la caja. Afina con las flechas: 1 pixel del proyector por toque, o 10 con "×10". Las líneas de la rejilla deben verse rectas sobre la caja y la flecha debe quedar arriba.
3. "Importar imagen o video…" abre Archivos. Si el video está en Fotos, primero guárdalo en Archivos desde Fotos (Compartir > Guardar en Archivos). Se usan videos H.264 o HEVC. El video se repite sin sonido.
4. Con el iPad conectado a la corriente, toca "Reiniciar el contador" y deja correr el video 30 minutos. Al final anota en `pruebas/fase-0.md` los cuadros por segundo, los cuadros perdidos y la temperatura. La meta es 60 de 60 y 0 perdidos.
5. Desconecta y vuelve a conectar el cable del proyector 20 veces. La app no debe cerrarse, y la salida debe volver sola con el video donde iba.

El mapeo se guarda solo: al cerrar y abrir la app, las esquinas y el contenido siguen igual. Si conectas un proyector de otra resolución, la superficie se escala para quedar en el mismo lugar.
