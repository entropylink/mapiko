// Matemáticas del mapeo. Sin dependencias: corre igual en el navegador y en Node.
// Coordenadas en pixeles del proyector. Esquinas en orden: arriba-izq, arriba-der, abajo-der, abajo-izq.
// Estas fórmulas son las que se portan después a MapikoCore en Swift.

// Homografía del cuadrado unitario al cuadrilátero (Heckbert).
// Devuelve null si el cuadrilátero no tiene una perspectiva válida (cóncavo, cruzado o aplastado).
export function homografia(q) {
  const [[x0, y0], [x1, y1], [x2, y2], [x3, y3]] = q;
  const dx1 = x1 - x2, dx2 = x3 - x2, dx3 = x0 - x1 + x2 - x3;
  const dy1 = y1 - y2, dy2 = y3 - y2, dy3 = y0 - y1 + y2 - y3;
  let g = 0, h = 0;
  if (Math.abs(dx3) > 1e-9 || Math.abs(dy3) > 1e-9) {
    const det = dx1 * dy2 - dx2 * dy1;
    if (Math.abs(det) < 1e-9) return null;
    g = (dx3 * dy2 - dx2 * dy3) / det;
    h = (dx1 * dy3 - dx3 * dy1) / det;
  }
  // w es lineal en (u, v): si es positivo en las cuatro esquinas, lo es en todo el cuadro.
  if (1 + g <= 1e-6 || 1 + h <= 1e-6 || 1 + g + h <= 1e-6) return null;
  const H = [x1 - x0 + g * x1, x3 - x0 + h * x3, x0, y1 - y0 + g * y1, y3 - y0 + h * y3, y0, g, h];
  const a = area(q);
  return Math.abs(a) < 1e-6 ? null : H;
}

export function aplicarH(H, u, v) {
  const w = H[6] * u + H[7] * v + 1;
  return [(H[0] * u + H[1] * v + H[2]) / w, (H[3] * u + H[4] * v + H[5]) / w];
}

export function bilineal(q, u, v) {
  const [[x0, y0], [x1, y1], [x2, y2], [x3, y3]] = q;
  return [
    (1 - v) * ((1 - u) * x0 + u * x1) + v * ((1 - u) * x3 + u * x2),
    (1 - v) * ((1 - u) * y0 + u * y1) + v * ((1 - u) * y3 + u * y2),
  ];
}

// Perspectiva si el cuadrilátero la admite; si no (por ejemplo, cóncavo), bilineal para no romper la imagen.
export function mapear(q, u, v, H = homografia(q)) {
  return H ? aplicarH(H, u, v) : bilineal(q, u, v);
}

// Catmull-Rom con puntos fantasma extrapolados: con dos valores es exactamente lineal
// y la curva pasa por cada punto de control.
function catmullRom(p0, p1, p2, p3, t) {
  const t2 = t * t, t3 = t2 * t;
  return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3);
}

export function curva(vals, s) {
  const n = vals.length;
  const x = Math.min(Math.max(s, 0), 1) * (n - 1);
  const i = Math.min(Math.floor(x), n - 2);
  const t = x - i;
  const g = (k) => (k < 0 ? 2 * vals[0] - vals[1] : k >= n ? 2 * vals[n - 1] - vals[n - 2] : vals[k]);
  return catmullRom(g(i - 1), g(i), g(i + 1), g(i + 2), t);
}

// La malla guarda desplazamientos sobre la perspectiva, no posiciones absolutas.
// Así, una malla sin tocar es perspectiva exacta, y mover las esquinas conserva los ajustes de la malla.
export function crearMalla(nx, ny) {
  return { nx, ny, off: Array.from({ length: nx * ny }, () => [0, 0]) };
}

export function desplazamiento(malla, u, v) {
  const { nx, ny, off } = malla;
  const filasX = [], filasY = [];
  for (let j = 0; j < ny; j++) {
    const fila = off.slice(j * nx, j * nx + nx);
    filasX.push(curva(fila.map((d) => d[0]), u));
    filasY.push(curva(fila.map((d) => d[1]), u));
  }
  return [curva(filasX, v), curva(filasY, v)];
}

// Punto de una superficie en coordenadas (u, v) de su contenido.
export function puntoSuperficie(s, u, v, H = homografia(s.pts)) {
  const p = mapear(s.pts, u, v, H);
  if (!s.malla) return p;
  const d = desplazamiento(s.malla, u, v);
  return [p[0] + d[0], p[1] + d[1]];
}

export function posMalla(s, i, j, H = homografia(s.pts)) {
  const { nx, ny, off } = s.malla;
  const p = mapear(s.pts, i / (nx - 1), j / (ny - 1), H);
  const d = off[j * nx + i];
  return [p[0] + d[0], p[1] + d[1]];
}

// Contorno de la superficie como polígono, para dibujar el borde y saber si un toque cae dentro.
export function contorno(s, porLado = 16) {
  if (s.tipo === 'triangulo') return s.pts.map((p) => [...p]);
  const H = homografia(s.pts);
  const out = [];
  const lados = [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]];
  for (const [u0, v0, u1, v1] of lados) {
    for (let k = 0; k < porLado; k++) {
      const t = k / porLado;
      out.push(puntoSuperficie(s, u0 + (u1 - u0) * t, v0 + (v1 - v0) * t, H));
    }
  }
  return out;
}

export function dentro([x, y], poly) {
  let adentro = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j];
    if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) adentro = !adentro;
  }
  return adentro;
}

export function area(poly) {
  let a = 0;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) a += (poly[j][0] + poly[i][0]) * (poly[j][1] - poly[i][1]);
  return a / 2;
}

// El candidato más cercano dentro del radio, o null. Es lo que suelda una esquina con la de otra superficie.
export function imantar(p, candidatos, radio) {
  let mejor = null, dMejor = radio * radio;
  for (const c of candidatos) {
    const d = (c[0] - p[0]) ** 2 + (c[1] - p[1]) ** 2;
    if (d <= dMejor) { dMejor = d; mejor = c; }
  }
  return mejor;
}

// Escala todo el mapeo cuando cambia la resolución de salida.
export function escalar(s, fx, fy) {
  s.pts = s.pts.map(([x, y]) => [x * fx, y * fy]);
  if (s.malla) s.malla.off = s.malla.off.map(([x, y]) => [x * fx, y * fy]);
}
