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
- Contenido: patrón, blanco, o una imagen o video del iPad.
- Deshacer, guardado automático en el navegador, exportar e importar `mapeo.json`.

## Qué no hace todavía

- Los videos e imágenes no se guardan: al recargar hay que volver a elegirlos.
- Máscaras bezier, recorte de entrada, zoom de la vista y cues: son de las fases siguientes.
- La foto de fondo se recorta al cuadro del proyector; no se alinea con marcadores.

## La prueba de esta fase

Con los dedos en el iPad, sobre una foto de una escena real, mapear tres superficies en menos de 5 minutos. Anota lo que estorbe: eso es lo que vale de este prototipo.

## Pruebas de las matemáticas

```bash
node --test pruebas.mjs
```
