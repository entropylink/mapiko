// Pruebas de las matemáticas del warp. Correr con: node --test prototipo/pruebas.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  homografia, aplicarH, bilineal, mapear, curva, crearMalla, desplazamiento,
  puntoSuperficie, posMalla, contorno, dentro, imantar, escalar,
} from './geometria.js';

const cerca = (a, b, tol = 1e-6) => {
  assert.ok(Math.abs(a[0] - b[0]) < tol && Math.abs(a[1] - b[1]) < tol, `${a} ≠ ${b}`);
};

// Un cuadrilátero en perspectiva típico: una pared vista de lado.
const Q = [[100, 120], [900, 60], [960, 700], [80, 620]];

test('la homografía lleva cada esquina del cuadro unitario a su esquina', () => {
  const H = homografia(Q);
  cerca(aplicarH(H, 0, 0), Q[0]);
  cerca(aplicarH(H, 1, 0), Q[1]);
  cerca(aplicarH(H, 1, 1), Q[2]);
  cerca(aplicarH(H, 0, 1), Q[3]);
});

test('el centro del contenido cae en el cruce de las diagonales (perspectiva real, no bilineal)', () => {
  const [[x0, y0], [x1, y1], [x2, y2], [x3, y3]] = Q;
  // Intersección de la diagonal 0-2 con la 1-3.
  const d = (x0 - x2) * (y1 - y3) - (y0 - y2) * (x1 - x3);
  const a = x0 * y2 - y0 * x2, b = x1 * y3 - y1 * x3;
  const cruce = [(a * (x1 - x3) - (x0 - x2) * b) / d, (a * (y1 - y3) - (y0 - y2) * b) / d];
  cerca(aplicarH(homografia(Q), 0.5, 0.5), cruce);
  // La bilineal no cumple esto en un cuadrilátero en perspectiva: por eso no basta.
  const bl = bilineal(Q, 0.5, 0.5);
  assert.ok(Math.hypot(bl[0] - cruce[0], bl[1] - cruce[1]) > 1);
});

test('un paralelogramo da una transformación afín', () => {
  const P = [[0, 0], [200, 50], [250, 250], [50, 200]];
  const H = homografia(P);
  assert.equal(H[6], 0);
  assert.equal(H[7], 0);
  cerca(aplicarH(H, 0.5, 0.5), [125, 125]);
});

test('un rectángulo alineado reparte el contenido de forma uniforme', () => {
  const R = [[0, 0], [1920, 0], [1920, 1080], [0, 1080]];
  cerca(mapear(R, 0.25, 0.75), [480, 810]);
});

test('cuadriláteros sin perspectiva válida devuelven null y mapear usa la bilineal', () => {
  const concavo = [[0, 0], [100, 0], [30, 30], [0, 100]];
  const cruzado = [[0, 0], [100, 100], [100, 0], [0, 100]];
  const aplastado = [[0, 0], [100, 0], [200, 0], [300, 0]];
  assert.equal(homografia(concavo), null);
  assert.equal(homografia(cruzado), null);
  assert.equal(homografia(aplastado), null);
  cerca(mapear(concavo, 0.5, 0.5), bilineal(concavo, 0.5, 0.5));
});

test('la curva pasa por cada punto de control y con dos puntos es lineal', () => {
  const vals = [0, 10, 5, 20];
  vals.forEach((v, i) => assert.ok(Math.abs(curva(vals, i / 3) - v) < 1e-9));
  assert.ok(Math.abs(curva([0, 10], 0.3) - 3) < 1e-9);
  assert.ok(Math.abs(curva([0, 10, 20, 30], 0.5) - 15) < 1e-9);
});

test('una malla sin tocar es exactamente la perspectiva', () => {
  const s = { tipo: 'cuadro', pts: Q, malla: crearMalla(4, 4) };
  for (const [u, v] of [[0.1, 0.2], [0.5, 0.5], [0.9, 0.33]]) {
    cerca(puntoSuperficie(s, u, v), aplicarH(homografia(Q), u, v));
  }
});

test('mover un punto de la malla mueve ese punto y deja fijas las esquinas', () => {
  const s = { tipo: 'cuadro', pts: Q, malla: crearMalla(3, 3) };
  const antes = posMalla(s, 1, 1);
  s.malla.off[1 * 3 + 1] = [25, -40];
  cerca(posMalla(s, 1, 1), [antes[0] + 25, antes[1] - 40]);
  cerca(puntoSuperficie(s, 0.5, 0.5), [antes[0] + 25, antes[1] - 40]);
  cerca(puntoSuperficie(s, 0, 0), Q[0]);
  cerca(puntoSuperficie(s, 1, 1), Q[2]);
  // El desplazamiento se desvanece hacia los bordes.
  const d = desplazamiento(s.malla, 0.25, 0.5);
  assert.ok(d[0] > 0 && d[0] < 25);
});

test('mover las esquinas conserva el ajuste de la malla', () => {
  const s = { tipo: 'cuadro', pts: Q.map((p) => [...p]), malla: crearMalla(3, 3) };
  s.malla.off[4] = [10, 10];
  s.pts[2] = [1000, 760];
  const base = mapear(s.pts, 0.5, 0.5);
  cerca(puntoSuperficie(s, 0.5, 0.5), [base[0] + 10, base[1] + 10]);
});

test('el contorno encierra el centro y deja fuera un punto lejano', () => {
  const s = { tipo: 'cuadro', pts: Q, malla: null };
  const poly = contorno(s);
  assert.equal(poly.length, 64);
  assert.ok(dentro(aplicarH(homografia(Q), 0.5, 0.5), poly));
  assert.ok(!dentro([1500, 900], poly));
  const t = { tipo: 'triangulo', pts: [[0, 0], [100, 0], [0, 100]] };
  assert.ok(dentro([20, 20], contorno(t)));
  assert.ok(!dentro([80, 80], contorno(t)));
});

test('imantar suelda solo dentro del radio y elige el más cercano', () => {
  const cands = [[100, 100], [108, 100], [300, 300]];
  assert.deepEqual(imantar([105, 100], cands, 10), [108, 100]);
  assert.equal(imantar([200, 200], cands, 10), null);
});

test('cambiar la resolución escala esquinas y malla', () => {
  const s = { tipo: 'cuadro', pts: [[1920, 1080], [0, 0], [960, 540], [0, 1080]], malla: crearMalla(2, 2) };
  s.malla.off[0] = [30, 30];
  escalar(s, 1280 / 1920, 720 / 1080);
  cerca(s.pts[0], [1280, 720]);
  cerca(s.malla.off[0], [20, 20]);
});
