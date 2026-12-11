// Mapiko, prototipo web del editor (Fase 1). Desechable: lo que se conserva es el diseño y geometria.js.
import { homografia, puntoSuperficie, posMalla, contorno, dentro, imantar, crearMalla, escalar } from './geometria.js';
import { ProgramaISF, parsearISF, valoresPorDefecto, texturaDeImagen } from './isf.js';

const MODO_SALIDA = new URLSearchParams(location.search).has('salida');
const CLAVE = 'mapiko.prototipo.v1';
const CLAVE_FONDO = 'mapiko.prototipo.fondo';
const COLORES = ['#c8f560', '#4fd8ff', '#ff7ac8', '#ffb347', '#9d8cff', '#5cf2a4', '#ff6b5c'];
const NOMBRES = { cuadro: 'Cuadro', triangulo: 'Triángulo', circulo: 'Círculo' };
const MALLAS = [0, 3, 4, 5, 6, 8];
const N = 24; // subdivisiones con que se dibuja cada superficie
const LIMA = '#c8f560', CIAN = '#4fd8ff';
const $ = (id) => document.getElementById(id);
const canal = 'BroadcastChannel' in window ? new BroadcastChannel('mapiko') : null;

// ---------- Estado ----------
function estadoNuevo() {
  return { res: [1920, 1080], superficies: [], fondoOpacidad: 0.6, soldar: true, patronPrueba: false, sig: 1 };
}
function cargar() {
  try {
    const e = JSON.parse(localStorage.getItem(CLAVE));
    if (e && Array.isArray(e.superficies)) return { ...estadoNuevo(), ...e };
  } catch {}
  return null;
}

let estado = cargar() || estadoNuevo();
let sel = null; // { id, punto: null | { tipo: 'c', k } | { tipo: 'm', i, j } }
let paso = 1;
let soloSalida = false;
let arrastre = null;
let numCuadro = 0;
const medios = new Map(); // id -> { tipo, el, nombre, archivo, tex, listo, cuadro }
let fondo = null; // { tex, img, texISF }

// Shaders ISF: los incluidos vienen de prototipo/shaders; los del usuario se guardan en el navegador (son texto).
const CLAVE_SHADERS = 'mapiko.prototipo.shaders';
const INCLUIDOS = ['ondas', 'rayas', 'eco', 'caleidoscopio'];
// Librerías de MadMapper (BSD) que sus Materials incluyen con #include.
const LIBRERIAS = ['MadCommon', 'MadNoise', 'MadSDF'];
const libreriasGLSL = {};
const biblioteca = new Map(); // id -> { nombre, fs, vs, imagenes: { NOMBRE: dataURL }, imgs, version, incluido }
const instancias = new Map(); // id de superficie -> { shaderId, version, prog, error }

const buscar = (id) => estado.superficies.find((s) => s.id === id);
const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

let tGuardar = 0;
function cambio({ panel = true } = {}) {
  clearTimeout(tGuardar);
  tGuardar = setTimeout(() => {
    try { localStorage.setItem(CLAVE, JSON.stringify(estado)); } catch (e) { avisar('No se pudo guardar: ' + e.message); }
  }, 250);
  canal?.postMessage({ tipo: 'estado', estado });
  if (panel) pintarPanel();
}

// ---------- Deshacer ----------
const historial = [], futuro = [];
let grupo = { clave: null, t: 0 };
function marcarPaso(antes = JSON.stringify(estado)) {
  historial.push(antes);
  if (historial.length > 60) historial.shift();
  futuro.length = 0;
  grupo = { clave: null, t: 0 };
}
// Varios toques seguidos sobre lo mismo (empujes, deslizadores) cuentan como un solo paso.
function pasoAgrupado(clave) {
  const ahora = performance.now();
  if (grupo.clave !== clave || ahora - grupo.t > 1000) { marcarPaso(); grupo.clave = clave; }
  grupo.t = ahora;
}
function deshacer() {
  if (!historial.length) return;
  futuro.push(JSON.stringify(estado));
  restaurar(historial.pop());
}
function rehacer() {
  if (!futuro.length) return;
  historial.push(JSON.stringify(estado));
  restaurar(futuro.pop());
}
function restaurar(json) {
  const resAntes = estado.res.join();
  estado = JSON.parse(json);
  if (estado.res.join() !== resAntes) acomodar();
  const s = sel && buscar(sel.id);
  if (!s) sel = null;
  else if (sel.punto?.tipo === 'm' && (!s.malla || sel.punto.i >= s.malla.nx || sel.punto.j >= s.malla.ny)) sel.punto = null;
  else if (sel.punto?.tipo === 'c' && sel.punto.k >= s.pts.length) sel.punto = null;
  grupo = { clave: null, t: 0 };
  claveParams = '';
  cambio();
}

// ---------- WebGL ----------
const cGL = $('gl'), cCapa = $('capa'), cLupa = $('lupa');
const gl = cGL.getContext('webgl2', { preserveDrawingBuffer: true, antialias: true, alpha: false, premultipliedAlpha: false });
if (!gl) {
  document.body.innerHTML = '<p style="padding:24px;color:#fff">Este navegador no tiene WebGL2.</p>';
  throw new Error('Sin WebGL2');
}

const VS = `#version 300 es
layout(location=0) in vec2 aPos;
layout(location=1) in vec2 aUv;
uniform vec2 uRes;
out vec2 vUv;
void main() {
  vUv = aUv;
  vec2 c = aPos / uRes * 2.0 - 1.0;
  gl_Position = vec4(c.x, -c.y, 0.0, 1.0);
}`;
const FS = `#version 300 es
precision highp float;
in vec2 vUv;
uniform sampler2D uTex;
uniform int uForma;     // 0 cuadro, 1 círculo, 2 sin máscara
uniform float uDifu;
uniform float uOpac;
uniform bool uVolteo;   // las texturas de ISF tienen el origen abajo
out vec4 color;
void main() {
  vec4 c = texture(uTex, uVolteo ? vec2(vUv.x, 1.0 - vUv.y) : vUv);
  float a = 1.0;
  if (uForma == 1) {
    float d = 1.0 - length(vUv - 0.5) * 2.0;
    a = smoothstep(0.0, max(uDifu, fwidth(d)), d);
  } else if (uForma == 0 && uDifu > 0.0) {
    float e = min(min(vUv.x, 1.0 - vUv.x), min(vUv.y, 1.0 - vUv.y));
    a = smoothstep(0.0, uDifu, e);
  }
  color = vec4(c.rgb, c.a * a * uOpac);
}`;

function compilar(tipo, fuente) {
  const sh = gl.createShader(tipo);
  gl.shaderSource(sh, fuente);
  gl.compileShader(sh);
  if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh));
  return sh;
}
const prog = gl.createProgram();
gl.attachShader(prog, compilar(gl.VERTEX_SHADER, VS));
gl.attachShader(prog, compilar(gl.FRAGMENT_SHADER, FS));
gl.linkProgram(prog);
if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(prog));
const U = Object.fromEntries(['uRes', 'uTex', 'uForma', 'uDifu', 'uOpac', 'uVolteo'].map((n) => [n, gl.getUniformLocation(prog, n)]));

const vao = gl.createVertexArray();
gl.bindVertexArray(vao);
const vbo = gl.createBuffer();
gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
gl.enableVertexAttribArray(0);
gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 16, 0);
gl.enableVertexAttribArray(1);
gl.vertexAttribPointer(1, 2, gl.FLOAT, false, 16, 8);
const indices = [];
for (let j = 0; j < N; j++) {
  for (let i = 0; i < N; i++) {
    const a = j * (N + 1) + i, b = a + 1, c = a + N + 1, d = c + 1;
    indices.push(a, b, c, b, d, c);
  }
}
gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(indices), gl.STATIC_DRAW);
const verts = new Float32Array((N + 1) * (N + 1) * 4);

function crearTex(fuente) {
  const t = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  if (fuente) subir(t, fuente);
  return t;
}
function subir(t, fuente) {
  gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, fuente);
}
const texBlanco = gl.createTexture();
gl.bindTexture(gl.TEXTURE_2D, texBlanco);
gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255]));

// Patrón de cada superficie: color, rejilla, nombre y dónde es "arriba".
const patrones = new Map();
function texPatron(s) {
  const clave = s.nombre + '|' + s.color;
  let p = patrones.get(s.id);
  if (p && p.clave === clave) return p.tex;
  const c = document.createElement('canvas');
  c.width = c.height = 512;
  const x = c.getContext('2d');
  x.fillStyle = s.color;
  x.fillRect(0, 0, 512, 512);
  x.strokeStyle = 'rgba(0,0,0,.35)';
  x.lineWidth = 2;
  for (let k = 64; k < 512; k += 64) {
    x.beginPath(); x.moveTo(k, 0); x.lineTo(k, 512); x.moveTo(0, k); x.lineTo(512, k); x.stroke();
  }
  x.strokeStyle = '#fff';
  x.lineWidth = 12;
  x.strokeRect(6, 6, 500, 500);
  x.fillStyle = '#000';
  x.textAlign = 'center';
  x.textBaseline = 'middle';
  x.font = 'bold 56px system-ui, sans-serif';
  x.fillText(s.nombre, 256, 256, 460);
  x.font = 'bold 30px system-ui, sans-serif';
  x.fillText('▲ arriba', 256, 56);
  if (p) gl.deleteTexture(p.tex);
  p = { clave, tex: crearTex(c) };
  patrones.set(s.id, p);
  return p.tex;
}

// Patrón de prueba de toda la salida: borde de 1 pixel, rejilla, centro y resolución.
let prueba = null;
function texPrueba() {
  const [w, h] = estado.res;
  const clave = w + 'x' + h;
  if (prueba?.clave === clave) return prueba.tex;
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const x = c.getContext('2d');
  x.strokeStyle = 'rgba(255,255,255,.45)';
  x.lineWidth = 1;
  for (let k = 1; k < 8; k++) {
    const gx = Math.round((w * k) / 8) + 0.5, gy = Math.round((h * k) / 8) + 0.5;
    x.beginPath(); x.moveTo(gx, 0); x.lineTo(gx, h); x.moveTo(0, gy); x.lineTo(w, gy); x.stroke();
  }
  x.strokeStyle = '#fff';
  x.strokeRect(0.5, 0.5, w - 1, h - 1);
  x.beginPath(); x.arc(w / 2, h / 2, h * 0.45, 0, Math.PI * 2); x.stroke();
  x.fillStyle = '#fff';
  x.textAlign = 'center';
  x.font = `bold ${Math.round(h / 18)}px system-ui, sans-serif`;
  x.fillText(`${w} × ${h}`, w / 2, h / 2 - h / 14);
  x.font = `${Math.round(h / 36)}px system-ui, sans-serif`;
  x.fillText('Si ves completo el borde blanco de 1 px, la salida llega exacta', w / 2, h / 2 + h / 12);
  if (prueba) gl.deleteTexture(prueba.tex);
  prueba = { clave, tex: crearTex(c) };
  return prueba.tex;
}

// Devuelve [textura, volteada]. Las salidas de ISF vienen con el origen abajo.
function texDe(s, texShader) {
  if (s.contenido === 'blanco') return [texBlanco, false];
  if (s.contenido === 'shader' && texShader.has(s.id)) return [texShader.get(s.id), true];
  if (s.contenido === 'medio') {
    const m = medios.get(s.medio);
    if (m) {
      if (m.tipo === 'video') {
        if (m.cuadro !== numCuadro && m.el.readyState >= 2) { subir(m.tex, m.el); m.cuadro = numCuadro; }
      } else if (!m.listo) { subir(m.tex, m.el); m.listo = true; }
      return [m.tex, false];
    }
  }
  return [texPatron(s), false];
}

// ---------- Shaders ----------
function tamanoSuperficie(s) {
  const xs = s.pts.map((p) => p[0]), ys = s.pts.map((p) => p[1]);
  const lado = (v) => Math.max(64, Math.min(2048, Math.round(v / 8) * 8));
  return [lado(Math.max(...xs) - Math.min(...xs)), lado(Math.max(...ys) - Math.min(...ys))];
}
// Imagen para una entrada "image" de ISF: un video, una imagen o la foto de fondo, subida con el origen abajo.
function imagenParaISF(ref) {
  if (ref === 'fondo' && fondo?.img) {
    fondo.texISF ??= texturaDeImagen(gl, fondo.img);
    return { tex: fondo.texISF, w: fondo.img.naturalWidth, h: fondo.img.naturalHeight };
  }
  const m = typeof ref === 'string' && ref.startsWith('m:') && medios.get(ref.slice(2));
  if (!m) return null;
  const w = m.tipo === 'video' ? m.el.videoWidth : m.el.naturalWidth;
  const h = m.tipo === 'video' ? m.el.videoHeight : m.el.naturalHeight;
  if (!w || (m.tipo === 'video' && m.el.readyState < 2)) return m.texISF ? { tex: m.texISF, w, h } : null;
  if (!m.texISF || (m.tipo === 'video' && m.cuadroISF !== numCuadro)) {
    m.texISF = texturaDeImagen(gl, m.el, m.texISF || undefined);
    m.cuadroISF = numCuadro;
  }
  return { tex: m.texISF, w, h };
}
function instanciaDe(s) {
  const def = biblioteca.get(s.shader);
  if (!def) return null;
  let ins = instancias.get(s.id);
  if (!ins || ins.shaderId !== s.shader || ins.version !== def.version) {
    ins?.prog?.destruir();
    ins = { shaderId: s.shader, version: def.version, prog: null, error: null };
    try {
      ins.prog = new ProgramaISF(gl, { fs: def.fs, vs: def.vs, imagenes: def.imgs, incluidos: { ...libreriasGLSL, ...(def.incluidos || {}) } });
    } catch (e) { ins.error = e.message; }
    instancias.set(s.id, ins);
    if (!MODO_SALIDA) pintarPanel();
  }
  return ins;
}
function correrShaders() {
  const out = new Map(), usadas = new Set();
  for (const s of estado.superficies) {
    if (s.oculta || s.contenido !== 'shader') continue;
    const ins = instanciaDe(s);
    if (!ins?.prog) continue;
    usadas.add(s.id);
    const entradas = ins.prog.isf.entradas;
    const valores = { ...valoresPorDefecto(entradas), ...(s.valores || {}) };
    const imagenes = {};
    for (const e of entradas) if (e.tipo === 'image') imagenes[e.NAME] = imagenParaISF(valores[e.NAME]);
    const [w, h] = tamanoSuperficie(s);
    try {
      out.set(s.id, ins.prog.dibujar(w, h, valores, imagenes));
    } catch (e) {
      ins.error = e.message;
      ins.prog.destruir();
      ins.prog = null;
      if (!MODO_SALIDA) pintarPanel();
    }
    // Los "event" de ISF duran un solo cuadro.
    for (const e of entradas) if (e.tipo === 'event' && s.valores?.[e.NAME]) s.valores[e.NAME] = false;
  }
  for (const [id, ins] of instancias) {
    const s = buscar(id);
    if (!s || s.contenido !== 'shader') { ins.prog?.destruir(); instancias.delete(id); }
  }
  return out;
}

// ---------- Dibujo ----------
function dibujarMalla(s, tex, forma, difu, volteo = false) {
  gl.bindTexture(gl.TEXTURE_2D, tex);
  gl.uniform1i(U.uVolteo, volteo ? 1 : 0);
  gl.uniform1i(U.uForma, forma);
  gl.uniform1f(U.uDifu, difu);
  if (s.tipo === 'triangulo') {
    const [a, b, c] = s.pts;
    verts.set([a[0], a[1], 0.5, 0, b[0], b[1], 1, 1, c[0], c[1], 0, 1]);
    gl.bufferData(gl.ARRAY_BUFFER, verts.subarray(0, 12), gl.DYNAMIC_DRAW);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    return;
  }
  const H = homografia(s.pts);
  let n = 0;
  for (let j = 0; j <= N; j++) {
    for (let i = 0; i <= N; i++) {
      const u = i / N, v = j / N;
      const p = puntoSuperficie(s, u, v, H);
      verts[n++] = p[0]; verts[n++] = p[1]; verts[n++] = u; verts[n++] = v;
    }
  }
  gl.bufferData(gl.ARRAY_BUFFER, verts, gl.DYNAMIC_DRAW);
  gl.drawElements(gl.TRIANGLES, N * N * 6, gl.UNSIGNED_SHORT, 0);
}
function rectCompleto() {
  const [w, h] = estado.res;
  return { tipo: 'rect', pts: [[0, 0], [w, 0], [w, h], [0, h]], malla: null };
}

let fpsN = 0, fpsT = 0;
function cuadro(t) {
  numCuadro++;
  fpsN++;
  if (t - fpsT >= 1000) {
    if (!MODO_SALIDA) $('fps').textContent = Math.round((fpsN * 1000) / (t - fpsT)) + ' fps';
    fpsN = 0; fpsT = t;
  }
  const texShader = correrShaders();
  gl.viewport(0, 0, cGL.width, cGL.height);
  gl.clearColor(0, 0, 0, 1);
  gl.clear(gl.COLOR_BUFFER_BIT);
  gl.useProgram(prog);
  gl.bindVertexArray(vao);
  gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
  gl.uniform2f(U.uRes, estado.res[0], estado.res[1]);
  gl.uniform1i(U.uTex, 0);
  gl.activeTexture(gl.TEXTURE0);
  gl.enable(gl.BLEND);
  gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);

  // La foto de fondo solo se ve en el editor, nunca en el proyector.
  if (!MODO_SALIDA && !soloSalida && fondo && estado.fondoOpacidad > 0) {
    gl.uniform1f(U.uOpac, estado.fondoOpacidad);
    dibujarMalla(rectCompleto(), fondo.tex, 2, 0);
  }
  gl.uniform1f(U.uOpac, 1);
  for (const s of estado.superficies) {
    if (s.oculta) continue;
    const forma = s.tipo === 'circulo' ? 1 : s.tipo === 'cuadro' ? 0 : 2;
    const [tex, volteo] = texDe(s, texShader);
    dibujarMalla(s, tex, forma, s.tipo === 'triangulo' ? 0 : s.difuminado || 0, volteo);
  }
  if (estado.patronPrueba) dibujarMalla(rectCompleto(), texPrueba(), 2, 0);

  if (!MODO_SALIDA) { dibujarCapa(); dibujarLupa(); }
  requestAnimationFrame(cuadro);
}

// ---------- Tamaño del lienzo ----------
let k = 1, dpr = 1; // k: pixeles de pantalla (CSS) por pixel del proyector
function acomodar() {
  dpr = Math.min(window.devicePixelRatio || 1, 2);
  const [w, h] = estado.res;
  let cw, ch;
  if (MODO_SALIDA) {
    cw = innerWidth; ch = innerHeight;
  } else {
    const r = $('escenario').getBoundingClientRect();
    const e = Math.min((r.width - 24) / w, (r.height - 24) / h);
    cw = Math.floor(w * e); ch = Math.floor(h * e);
    $('marco').style.width = cw + 'px';
    $('marco').style.height = ch + 'px';
  }
  k = cw / w;
  for (const c of [cGL, cCapa]) { c.width = Math.round(cw * dpr); c.height = Math.round(ch * dpr); }
  cLupa.width = cLupa.height = Math.round(150 * dpr);
}

// ---------- Capa de edición y lupa ----------
const aPantalla = (p) => [p[0] * k, p[1] * k];
function trazar(x, pts, cerrar) {
  x.beginPath();
  pts.forEach((p, i) => (i ? x.lineTo(p[0], p[1]) : x.moveTo(p[0], p[1])));
  if (cerrar) x.closePath();
}
function asa(x, p, r, relleno, borde) {
  x.beginPath();
  x.arc(p[0], p[1], r, 0, Math.PI * 2);
  if (relleno) { x.fillStyle = relleno; x.fill(); }
  x.lineWidth = 2;
  x.strokeStyle = borde;
  x.stroke();
}
function dibujarCapa() {
  const x = cCapa.getContext('2d');
  x.setTransform(1, 0, 0, 1, 0, 0);
  x.clearRect(0, 0, cCapa.width, cCapa.height);
  if (soloSalida) return;
  x.setTransform(dpr, 0, 0, dpr, 0, 0);
  for (const s of estado.superficies) {
    if (s.oculta) continue;
    const es = sel?.id === s.id;
    trazar(x, contorno(s).map(aPantalla), true);
    x.setLineDash(s.bloqueada ? [6, 5] : []);
    x.lineWidth = es ? 2 : 1;
    x.strokeStyle = es ? LIMA : 'rgba(255,255,255,.6)';
    x.stroke();
    x.setLineDash([]);
    if (s.bloqueada) continue;
    if (es && s.malla) {
      const { nx, ny } = s.malla;
      const H = homografia(s.pts);
      const P = (i, j) => aPantalla(posMalla(s, i, j, H));
      x.lineWidth = 1;
      x.strokeStyle = 'rgba(79,216,255,.7)';
      for (let j = 0; j < ny; j++) { trazar(x, Array.from({ length: nx }, (_, i) => P(i, j))); x.stroke(); }
      for (let i = 0; i < nx; i++) { trazar(x, Array.from({ length: ny }, (_, j) => P(i, j))); x.stroke(); }
      for (let j = 0; j < ny; j++) {
        for (let i = 0; i < nx; i++) {
          if ((i === 0 || i === nx - 1) && (j === 0 || j === ny - 1)) continue;
          const elegido = sel.punto?.tipo === 'm' && sel.punto.i === i && sel.punto.j === j;
          asa(x, P(i, j), elegido ? 9 : 7, elegido ? null : 'rgba(0,0,0,.5)', CIAN);
        }
      }
    }
    s.pts.forEach((p, i) => {
      const elegido = es && sel.punto?.tipo === 'c' && sel.punto.k === i;
      asa(x, aPantalla(p), es ? 11 : 6, elegido ? null : 'rgba(0,0,0,.55)', es ? LIMA : '#fff');
      if (elegido) { const q = aPantalla(p); x.fillStyle = LIMA; x.fillRect(q[0] - 1, q[1] - 1, 2, 2); }
    });
  }
}

function puntoArrastrado() {
  const { s, punto } = arrastre;
  return punto.tipo === 'c' ? s.pts[punto.k] : posMalla(s, punto.i, punto.j);
}
// La lupa muestra lo que el dedo tapa, cuatro veces más grande, con una cruz en el punto exacto.
function dibujarLupa() {
  if (!arrastre?.punto || !arrastre.movido) { cLupa.style.display = 'none'; return; }
  const [px, py] = aPantalla(puntoArrastrado());
  const Z = 4, L = 150;
  const x = cLupa.getContext('2d');
  x.setTransform(1, 0, 0, 1, 0, 0);
  x.fillStyle = '#000';
  x.fillRect(0, 0, cLupa.width, cLupa.height);
  x.imageSmoothingEnabled = false;
  x.setTransform(Z, 0, 0, Z, cLupa.width / 2 - px * dpr * Z, cLupa.height / 2 - py * dpr * Z);
  x.drawImage(cGL, 0, 0);
  x.drawImage(cCapa, 0, 0);
  x.setTransform(1, 0, 0, 1, 0, 0);
  const m = cLupa.width / 2;
  x.strokeStyle = '#ff2d6f';
  x.lineWidth = 1 * dpr;
  x.beginPath(); x.moveTo(m, m - 18 * dpr); x.lineTo(m, m + 18 * dpr); x.moveTo(m - 18 * dpr, m); x.lineTo(m + 18 * dpr, m); x.stroke();
  const mr = $('marco').getBoundingClientRect(), er = $('escenario').getBoundingClientRect();
  let top = mr.top - er.top + py - L - 70;
  if (top < 4) top = mr.top - er.top + py + 70;
  cLupa.style.left = mr.left - er.left + px - L / 2 + 'px';
  cLupa.style.top = top + 'px';
  cLupa.style.display = 'block';
}

// ---------- Toques ----------
function aProyector(e) {
  const r = cCapa.getBoundingClientRect();
  return [(e.clientX - r.left) / k, (e.clientY - r.top) / k];
}
const dist2 = (a, b) => (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2;
function esquinaCercana(s, p, radio) {
  let mejor = null, d = radio * radio;
  s.pts.forEach((q, i) => { const dd = dist2(p, q); if (dd <= d) { d = dd; mejor = i; } });
  return mejor;
}
function buscarToque(p, radio) {
  const actual = sel && buscar(sel.id);
  if (actual && !actual.oculta && !actual.bloqueada) {
    const c = esquinaCercana(actual, p, radio);
    if (c !== null) return { s: actual, punto: { tipo: 'c', k: c } };
    if (actual.malla) {
      const { nx, ny } = actual.malla;
      const H = homografia(actual.pts);
      let mejor = null, d = radio * radio;
      for (let j = 0; j < ny; j++) {
        for (let i = 0; i < nx; i++) {
          const dd = dist2(p, posMalla(actual, i, j, H));
          if (dd <= d) { d = dd; mejor = { tipo: 'm', i, j }; }
        }
      }
      if (mejor) return { s: actual, punto: mejor };
    }
  }
  const deArriba = [...estado.superficies].reverse().filter((s) => !s.oculta);
  for (const s of deArriba) {
    if (s.bloqueada) continue;
    const c = esquinaCercana(s, p, radio);
    if (c !== null) return { s, punto: { tipo: 'c', k: c } };
  }
  for (const s of deArriba) if (dentro(p, contorno(s))) return { s, punto: null };
  return null;
}
// Esquinas de otras superficies que están soldadas a esta (en el mismo lugar).
function socios(s, kEsq) {
  const p = s.pts[kEsq], out = [];
  for (const o of estado.superficies) {
    if (o.id === s.id || o.oculta) continue;
    o.pts.forEach((q, i) => { if (dist2(p, q) < 0.25) out.push({ id: o.id, k: i }); });
  }
  return out;
}
function esquinasAjenas(s, excluir) {
  const out = [];
  for (const o of estado.superficies) {
    if (o.id === s.id || o.oculta) continue;
    o.pts.forEach((q, i) => { if (!excluir.some((x) => x.id === o.id && x.k === i)) out.push(q); });
  }
  return out;
}

cCapa.addEventListener('pointerdown', (e) => {
  if (soloSalida || arrastre) return;
  const p = aProyector(e);
  const radio = (e.pointerType === 'mouse' ? 12 : 28) / k;
  const hit = buscarToque(p, radio);
  if (!hit) { sel = null; pintarPanel(); return; }
  sel = { id: hit.s.id, punto: hit.punto };
  if (hit.s.bloqueada) { pintarPanel(); return; }
  cCapa.setPointerCapture(e.pointerId);
  arrastre = {
    pid: e.pointerId, s: hit.s, punto: hit.punto, inicio: p, antes: JSON.stringify(estado), movido: false,
    orig: JSON.parse(JSON.stringify({ pts: hit.s.pts, off: hit.s.malla?.off || null })),
    socios: hit.punto?.tipo === 'c' && estado.soldar ? socios(hit.s, hit.punto.k) : [],
  };
  pintarPanel();
});
cCapa.addEventListener('pointermove', (e) => {
  if (!arrastre || e.pointerId !== arrastre.pid) return;
  const p = aProyector(e);
  const dx = p[0] - arrastre.inicio[0], dy = p[1] - arrastre.inicio[1];
  if (!arrastre.movido && Math.hypot(dx, dy) * k < 3) return;
  arrastre.movido = true;
  const { s, punto, orig } = arrastre;
  if (!punto) {
    s.pts = orig.pts.map(([x, y]) => [x + dx, y + dy]);
  } else if (punto.tipo === 'c') {
    let q = [orig.pts[punto.k][0] + dx, orig.pts[punto.k][1] + dy];
    if (estado.soldar) {
      const m = imantar(q, esquinasAjenas(s, arrastre.socios), 14 / k);
      if (m) q = [m[0], m[1]];
    }
    s.pts[punto.k] = q;
    for (const so of arrastre.socios) buscar(so.id).pts[so.k] = [q[0], q[1]];
  } else {
    const n = punto.j * s.malla.nx + punto.i;
    s.malla.off[n] = [orig.off[n][0] + dx, orig.off[n][1] + dy];
  }
  cambio({ panel: false });
});
function soltar(e) {
  if (!arrastre || e.pointerId !== arrastre.pid) return;
  if (arrastre.movido) marcarPaso(arrastre.antes);
  arrastre = null;
  cLupa.style.display = 'none';
  cambio();
}
cCapa.addEventListener('pointerup', soltar);
cCapa.addEventListener('pointercancel', soltar);
cCapa.addEventListener('contextmenu', (e) => e.preventDefault());
document.addEventListener('gesturestart', (e) => e.preventDefault());

// ---------- Acciones ----------
function nueva(tipo) {
  marcarPaso();
  const [w, h] = estado.res;
  const n = estado.superficies.length % 5;
  const cx = w / 2 + (n - 2) * 50, cy = h / 2 + (n - 2) * 40;
  const b = h * 0.18, a = tipo === 'circulo' ? b : w * 0.14;
  const pts = tipo === 'triangulo'
    ? [[cx, cy - b], [cx + a, cy + b], [cx - a, cy + b]]
    : [[cx - a, cy - b], [cx + a, cy - b], [cx + a, cy + b], [cx - a, cy + b]];
  const s = {
    id: 's' + estado.sig, nombre: `${NOMBRES[tipo]} ${estado.sig}`, tipo, pts, malla: null,
    contenido: 'patron', medio: null, oculta: false, bloqueada: false, difuminado: 0,
    color: COLORES[(estado.sig - 1) % COLORES.length],
  };
  estado.sig++;
  estado.superficies.push(s);
  sel = { id: s.id, punto: null };
  cambio();
}
function seleccionada() { return sel && buscar(sel.id); }
function accion(acc, s) {
  const lista = estado.superficies, i = lista.indexOf(s);
  if (acc === 'elegir') { sel = { id: s.id, punto: null }; pintarPanel(); return; }
  if (acc === 'renombrar') {
    const nombre = prompt('Nombre de la superficie', s.nombre);
    if (!nombre || nombre === s.nombre) return;
    marcarPaso(); s.nombre = nombre.slice(0, 40);
  } else if (acc === 'ocultar') { marcarPaso(); s.oculta = !s.oculta; }
  else if (acc === 'bloquear') { marcarPaso(); s.bloqueada = !s.bloqueada; }
  else if (acc === 'subir') { if (i === lista.length - 1) return; marcarPaso(); [lista[i], lista[i + 1]] = [lista[i + 1], lista[i]]; }
  else if (acc === 'bajar') { if (i === 0) return; marcarPaso(); [lista[i], lista[i - 1]] = [lista[i - 1], lista[i]]; }
  else if (acc === 'duplicar') {
    marcarPaso();
    const c = JSON.parse(JSON.stringify(s));
    Object.assign(c, { id: 's' + estado.sig, nombre: s.nombre + ' copia', color: COLORES[(estado.sig - 1) % COLORES.length], bloqueada: false });
    estado.sig++;
    c.pts = c.pts.map(([x, y]) => [x + 40, y + 40]);
    lista.splice(i + 1, 0, c);
    sel = { id: c.id, punto: null };
  } else if (acc === 'borrar') {
    marcarPaso(); lista.splice(i, 1); sel = null;
  }
  cambio();
}
function empujar(dx, dy) {
  const s = seleccionada();
  if (!s || s.bloqueada) return;
  const pt = sel.punto;
  pasoAgrupado('empuje:' + s.id + ':' + JSON.stringify(pt));
  if (!pt) s.pts = s.pts.map(([x, y]) => [x + dx, y + dy]);
  else if (pt.tipo === 'c') {
    const so = estado.soldar ? socios(s, pt.k) : [];
    const q = [s.pts[pt.k][0] + dx, s.pts[pt.k][1] + dy];
    s.pts[pt.k] = q;
    so.forEach((o) => { buscar(o.id).pts[o.k] = [q[0], q[1]]; });
  } else {
    const n = pt.j * s.malla.nx + pt.i;
    s.malla.off[n] = [s.malla.off[n][0] + dx, s.malla.off[n][1] + dy];
  }
  cambio();
}
function cambiarMalla(dir) {
  const s = seleccionada();
  if (!s || s.tipo === 'triangulo') return;
  const actual = s.malla ? s.malla.nx : 0;
  const idx = Math.max(0, Math.min(MALLAS.length - 1, MALLAS.indexOf(actual) + dir));
  if (MALLAS[idx] === actual) return;
  marcarPaso();
  s.malla = MALLAS[idx] ? crearMalla(MALLAS[idx], MALLAS[idx]) : null;
  if (sel.punto?.tipo === 'm') sel.punto = null;
  cambio();
}
function siguientePunto(dir) {
  const s = seleccionada();
  if (!s) return;
  const n = s.pts.length;
  const actual = sel.punto?.tipo === 'c' ? sel.punto.k : dir > 0 ? -1 : 0;
  sel.punto = { tipo: 'c', k: (actual + dir + n) % n };
  pintarPanel();
}
function alternarSoloSalida() {
  soloSalida = !soloSalida;
  document.body.classList.toggle('solo-salida', soloSalida);
  if (soloSalida) { avisar('Toca dos veces para volver al editor'); mantenerDespierto(); }
}
async function mantenerDespierto() {
  try { await navigator.wakeLock?.request('screen'); } catch {}
}

// ---------- Medios y foto de fondo ----------
async function crearMedio(id, archivo) {
  const url = URL.createObjectURL(archivo);
  const esVideo = archivo.type.startsWith('video');
  let el;
  if (esVideo) {
    el = document.createElement('video');
    Object.assign(el, { src: url, muted: true, loop: true, playsInline: true, autoplay: true });
    el.setAttribute('playsinline', '');
    el.setAttribute('muted', '');
    el.play().catch(() => {});
  } else {
    el = new Image();
    el.src = url;
    try { await el.decode(); } catch { avisar('No se pudo abrir ' + archivo.name); return null; }
  }
  const m = { tipo: esVideo ? 'video' : 'imagen', el, nombre: archivo.name, archivo, tex: crearTex(), listo: false, cuadro: -1 };
  medios.set(id, m);
  return m;
}
async function elegirMedio(archivo) {
  const s = seleccionada();
  if (!s) return;
  const id = 'm' + Date.now();
  if (!(await crearMedio(id, archivo))) return;
  canal?.postMessage({ tipo: 'medio', id, archivo });
  marcarPaso();
  s.contenido = 'medio';
  s.medio = id;
  cambio();
}
function ponerFondo(src) {
  const img = new Image();
  img.onload = () => {
    fondo ??= { tex: crearTex() };
    subir(fondo.tex, img);
    fondo.img = img;
    if (fondo.texISF) { gl.deleteTexture(fondo.texISF); fondo.texISF = null; }
  };
  img.src = src;
}
// La foto se recorta para llenar el cuadro del proyector y se guarda reducida para que quepa en el navegador.
function elegirFondo(archivo) {
  const url = URL.createObjectURL(archivo);
  const img = new Image();
  img.onload = () => {
    const [w, h] = estado.res;
    const cw = Math.min(w, 1920), ch = Math.round((cw * h) / w);
    const c = document.createElement('canvas');
    c.width = cw; c.height = ch;
    const e = Math.max(cw / img.naturalWidth, ch / img.naturalHeight);
    const iw = img.naturalWidth * e, ih = img.naturalHeight * e;
    c.getContext('2d').drawImage(img, (cw - iw) / 2, (ch - ih) / 2, iw, ih);
    const datos = c.toDataURL('image/jpeg', 0.85);
    URL.revokeObjectURL(url);
    ponerFondo(datos);
    try { localStorage.setItem(CLAVE_FONDO, datos); } catch { avisar('La foto no cabe en el navegador: no seguirá al recargar'); }
  };
  img.src = url;
}

// ---------- Biblioteca de shaders ----------
const decodificar = (src) => new Promise((ok, mal) => {
  const i = new Image();
  i.onload = () => ok(i);
  i.onerror = () => mal(new Error('imagen ilegible'));
  i.src = src;
});
const aDataURL = (f) => new Promise((ok, mal) => {
  const r = new FileReader();
  r.onload = () => ok(r.result);
  r.onerror = mal;
  r.readAsDataURL(f);
});
async function registrarShader(id, def) {
  const imgs = {};
  for (const [n, src] of Object.entries(def.imagenes || {})) { try { imgs[n] = await decodificar(src); } catch {} }
  const previo = biblioteca.get(id);
  biblioteca.set(id, { ...def, imgs, version: (previo?.version || 0) + 1 });
}
function guardarBiblioteca() {
  const propios = {};
  for (const [id, d] of biblioteca) if (!d.incluido) propios[id] = { nombre: d.nombre, fs: d.fs, vs: d.vs, imagenes: d.imagenes, incluidos: d.incluidos };
  try { localStorage.setItem(CLAVE_SHADERS, JSON.stringify(propios)); } catch { avisar('Los shaders no caben en el navegador: no seguirán al recargar'); }
}
async function cargarBiblioteca() {
  await Promise.all(LIBRERIAS.map(async (n) => {
    try {
      const r = await fetch(`shaders/madmapper/${n}.glsl`);
      if (r.ok) libreriasGLSL[n + '.glsl'] = await r.text();
    } catch {}
  }));
  await Promise.all(INCLUIDOS.map(async (n) => {
    try {
      const r = await fetch(`shaders/${n}.fs`);
      if (r.ok) await registrarShader('i:' + n, { nombre: n, fs: await r.text(), vs: null, imagenes: {}, incluido: true });
    } catch {}
  }));
  let propios = {};
  try { propios = JSON.parse(localStorage.getItem(CLAVE_SHADERS)) || {}; } catch {}
  for (const [id, d] of Object.entries(propios)) await registrarShader(id, d);
  pintarPanel();
}
// Se eligen juntos el .fs, su .vs si lo tiene, las imágenes de IMPORTED y los .glsl que incluye
// (un Material de MadMapper es una carpeta: se eligen todos sus archivos).
async function cargarArchivosShader(archivos) {
  const lista = [...archivos];
  const fuentes = lista.filter((f) => /\.(fs|frag|isf)$/i.test(f.name));
  if (!fuentes.length) { avisar('Elige un archivo .fs (puedes incluir su .vs, sus .glsl y sus imágenes)', 4000); return; }
  const incluidos = {};
  for (const f of lista) if (/\.glsl$/i.test(f.name)) incluidos[f.name] = await f.text();
  let ultimo = null;
  for (const f of fuentes) {
    const base = f.name.replace(/\.[^.]+$/, '');
    const fs = await f.text();
    let isf;
    try { isf = parsearISF(fs); } catch (e) { avisar(`${f.name}: ${e.message}`, 6000); continue; }
    const fv = lista.find((x) => x.name.toLowerCase() === base.toLowerCase() + '.vs');
    const imagenes = {}, faltan = [];
    for (const imp of isf.importados) {
      const nombre = String(imp.PATH || '').split(/[\\/]/).pop();
      const img = lista.find((x) => x.name === nombre);
      if (img) imagenes[imp.NAME] = await aDataURL(img); else faltan.push(nombre);
    }
    const id = 'u:' + base;
    const def = { nombre: base, fs, vs: fv ? await fv.text() : null, imagenes, incluidos };
    await registrarShader(id, def);
    canal?.postMessage({ tipo: 'shader', id, def });
    if (faltan.length) avisar(`${base}: faltan ${faltan.join(', ')}. Elígelas junto con el .fs.`, 6000);
    ultimo = id;
  }
  guardarBiblioteca();
  const s = seleccionada();
  if (ultimo && s) { marcarPaso(); s.contenido = 'shader'; s.shader = ultimo; s.valores = {}; cambio(); } else pintarPanel();
}

// ---------- Parámetros del shader ----------
const aHex = (c = [1, 1, 1, 1]) => '#' + c.slice(0, 3).map((x) => Math.round(Math.max(0, Math.min(1, x)) * 255).toString(16).padStart(2, '0')).join('');
const deHex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255);
function isfDe(s) {
  const def = biblioteca.get(s.shader);
  if (!def) return null;
  const ins = instancias.get(s.id);
  try { return (ins?.shaderId === s.shader && ins.prog?.isf) || parsearISF(def.fs); } catch { return null; }
}
function valorDe(s, n) {
  if (s.valores && n in s.valores) return s.valores[n];
  const isf = isfDe(s);
  return isf ? valoresPorDefecto(isf.entradas)[n] : undefined;
}
function controlDe(e, val) {
  const n = esc(e.NAME);
  const fila = (html) => `<div class="param"><span>${esc(e.LABEL || e.NAME)}</span>${html}</div>`;
  const paso = (a, b) => (b - a) / 200;
  switch (e.tipo) {
    case 'float': {
      const min = e.MIN ?? 0, max = e.MAX ?? 1;
      return fila(`<input type="range" data-p="${n}" min="${min}" max="${max}" step="${paso(min, max)}" value="${val}">`);
    }
    case 'int': {
      const min = e.MIN ?? 0, max = e.MAX ?? Math.max(10, min + 10);
      return fila(`<input type="range" data-p="${n}" min="${min}" max="${max}" step="1" value="${val}"><span class="valor">${val}</span>`);
    }
    case 'floatrange': { // MadMapper: un rango (mínimo, máximo)
      const min = e.MIN ?? 0, max = e.MAX ?? 1;
      return fila([0, 1].map((i) => `<input type="range" data-p="${n}" data-eje="${i}" min="${min}" max="${max}" step="${paso(min, max)}" value="${val?.[i] ?? min}">`).join(''));
    }
    case 'curve': return fila('<span class="nota">curva: se usa la del archivo</span>');
    case 'bool': return fila(`<button data-p="${n}" data-bool class="${val ? 'activo' : ''}">${val ? 'Sí' : 'No'}</button>`);
    case 'event': return fila(`<button data-p="${n}" data-evento>Disparar</button>`);
    case 'long': {
      const vals = e.VALUES || Array.from({ length: Math.min(64, (e.MAX ?? 10) - (e.MIN ?? 0) + 1) }, (_, i) => (e.MIN ?? 0) + i);
      const etiquetas = e.LABELS || vals.map(String);
      return fila(`<select data-p="${n}" data-long>${vals.map((x, i) => `<option value="${x}" ${+x === +val ? 'selected' : ''}>${esc(etiquetas[i] ?? x)}</option>`).join('')}</select>`);
    }
    case 'color': return fila(`<input type="color" data-p="${n}" data-color value="${aHex(val)}">`);
    case 'point2d': {
      const grande = (e.DEFAULT || []).some((x) => x > 1);
      const min = e.MIN || [0, 0], max = e.MAX || (grande ? [2048, 2048] : [1, 1]);
      return fila([0, 1].map((i) => `<input type="range" data-p="${n}" data-eje="${i}" min="${min[i]}" max="${max[i]}" step="${paso(min[i], max[i])}" value="${val?.[i] ?? 0}">`).join(''));
    }
    case 'image': {
      const ops = [['', 'Nada'], ...(fondo?.img ? [['fondo', 'Foto de fondo']] : []), ...[...medios].map(([id, m]) => ['m:' + id, m.nombre])];
      return fila(`<select data-p="${n}" data-imagen>${ops.map(([x, t]) => `<option value="${x}" ${x === (val || '') ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>`);
    }
    default: return fila('<span class="nota">audio: por ahora en silencio</span>');
  }
}
let claveParams = '';
function pintarParametros(s) {
  const cont = $('parametros');
  const def = s?.contenido === 'shader' ? biblioteca.get(s.shader) : null;
  const ins = def ? instancias.get(s.id) : null;
  const clave = def ? [s.id, s.shader, def.version, ins?.shaderId, ins?.error || '', ins?.prog ? 1 : 0, medios.size, fondo?.img ? 1 : 0].join('|') : '';
  if (clave === claveParams) return;
  claveParams = clave;
  if (!clave) { cont.innerHTML = ''; return; }
  if (ins?.shaderId === s.shader && ins.error) { cont.innerHTML = `<div class="error">${esc(ins.error)}</div>`; return; }
  const isf = isfDe(s);
  if (!isf) { cont.innerHTML = ''; return; }
  const desc = isf.meta.DESCRIPTION ? `<div class="nota">${esc(isf.meta.DESCRIPTION)}</div>` : '';
  cont.innerHTML = desc + isf.entradas.filter((e) => !e.oculta).map((e) => controlDe(e, valorDe(s, e.NAME))).join('');
}
function conectarParametros() {
  $('parametros').addEventListener('input', (ev) => {
    const el = ev.target.closest('[data-p]');
    const s = seleccionada();
    if (!el || !s || el.tagName === 'BUTTON') return;
    const n = el.dataset.p;
    s.valores ??= {};
    pasoAgrupado('param:' + s.id + ':' + n);
    if (el.dataset.eje !== undefined) {
      const v = [...(valorDe(s, n) || [0, 0])];
      v[+el.dataset.eje] = +el.value;
      s.valores[n] = v;
    } else if (el.dataset.color !== undefined) s.valores[n] = [...deHex(el.value), (valorDe(s, n) || [1, 1, 1, 1])[3] ?? 1];
    else if (el.dataset.imagen !== undefined) s.valores[n] = el.value;
    else {
      s.valores[n] = +el.value;
      if (el.nextElementSibling?.classList.contains('valor')) el.nextElementSibling.textContent = el.value;
    }
    cambio({ panel: false });
  });
  $('parametros').addEventListener('click', (ev) => {
    const el = ev.target.closest('button[data-p]');
    const s = seleccionada();
    if (!el || !s) return;
    const n = el.dataset.p;
    s.valores ??= {};
    if (el.dataset.evento !== undefined) { s.valores[n] = true; cambio({ panel: false }); return; }
    marcarPaso();
    const v = !valorDe(s, n);
    s.valores[n] = v;
    el.textContent = v ? 'Sí' : 'No';
    el.classList.toggle('activo', v);
    cambio({ panel: false });
  });
}

// ---------- Panel ----------
function pintarPanel() {
  if (MODO_SALIDA) return;
  const ss = [...estado.superficies].reverse();
  $('lista').innerHTML = ss.length
    ? ss.map((s) => `<div class="item ${sel?.id === s.id ? 'sel' : ''}" data-id="${s.id}">
        <span class="punto" style="background:${s.color}"></span>
        <span class="nombre" data-acc="elegir">${esc(s.nombre)}</span>
        <button data-acc="ocultar" class="${s.oculta ? '' : 'on'}" title="Mostrar u ocultar">${s.oculta ? '◌' : '◉'}</button>
        <button data-acc="bloquear" class="${s.bloqueada ? 'on' : ''}" title="Bloquear">${s.bloqueada ? '🔒' : '🔓'}</button>
      </div>`).join('')
    : '<div class="vacio">Agrega una superficie para empezar</div>';

  const s = seleccionada();
  $('seccionSel').style.display = s ? '' : 'none';
  if (s) {
    $('tituloSel').textContent = s.nombre;
    const ops = [['patron', 'Patrón'], ['blanco', 'Blanco']];
    for (const [id, m] of medios) ops.push(['m:' + id, (m.tipo === 'video' ? '🎞 ' : '🖼 ') + m.nombre]);
    for (const [id, d] of biblioteca) ops.push(['sh:' + id, '✨ ' + d.nombre]);
    const actual = s.contenido === 'medio' && medios.has(s.medio) ? 'm:' + s.medio
      : s.contenido === 'shader' && biblioteca.has(s.shader) ? 'sh:' + s.shader
      : s.contenido === 'blanco' ? 'blanco' : 'patron';
    $('contenido').innerHTML = ops.map(([v, t]) => `<option value="${v}" ${v === actual ? 'selected' : ''}>${esc(t)}</option>`).join('');
    const triangulo = s.tipo === 'triangulo';
    $('filaMalla').style.display = triangulo ? 'none' : '';
    $('filaDifu').style.display = triangulo ? 'none' : '';
    $('mallaValor').textContent = s.malla ? `${s.malla.nx}×${s.malla.ny}` : 'no';
    $('difu').value = s.difuminado || 0;
    const pt = sel.punto;
    $('puntoSel').textContent = !pt ? '· toda la superficie' : pt.tipo === 'c' ? `· esquina ${pt.k + 1}` : `· malla ${pt.i + 1},${pt.j + 1}`;
  }
  pintarParametros(s);
  $('paso').textContent = paso + ' px';
  $('bDeshacer').disabled = !historial.length;
  $('bRehacer').disabled = !futuro.length;
  $('bSoldar').classList.toggle('activo', estado.soldar);
  $('bPrueba').classList.toggle('activo', estado.patronPrueba);
  $('opFondo').value = estado.fondoOpacidad;
  $('resolucion').value = estado.res.join('×');
}

function conectarPanel() {
  $('bDeshacer').onclick = deshacer;
  $('bRehacer').onclick = rehacer;
  document.querySelectorAll('[data-nueva]').forEach((b) => { b.onclick = () => nueva(b.dataset.nueva); });
  $('lista').onclick = (e) => {
    const acc = e.target.closest('[data-acc]')?.dataset.acc;
    const id = e.target.closest('[data-id]')?.dataset.id;
    if (acc && id) accion(acc, buscar(id));
  };
  $('lista').ondblclick = (e) => {
    const id = e.target.closest('[data-id]')?.dataset.id;
    if (id) accion('renombrar', buscar(id));
  };
  $('tituloSel').insertAdjacentHTML('afterend', `<div class="fila" style="margin-bottom:8px">
      <button data-sel="renombrar">✎ Nombre</button><button data-sel="subir">▲</button><button data-sel="bajar">▼</button>
      <button data-sel="duplicar">⧉ Duplicar</button><button data-sel="borrar" class="peligro">✕</button></div>`);
  document.querySelectorAll('[data-sel]').forEach((b) => { b.onclick = () => { const s = seleccionada(); if (s) accion(b.dataset.sel, s); }; });
  $('contenido').insertAdjacentHTML('afterend', '<label class="boton" for="archivoMedio">🎞 Archivo…</label>');
  $('contenido').onchange = (e) => {
    const s = seleccionada();
    if (!s) return;
    marcarPaso();
    const v = e.target.value;
    if (v.startsWith('m:')) { s.contenido = 'medio'; s.medio = v.slice(2); }
    else if (v.startsWith('sh:')) { if (s.shader !== v.slice(3)) s.valores = {}; s.contenido = 'shader'; s.shader = v.slice(3); }
    else { s.contenido = v; }
    cambio();
  };
  $('archivoMedio').onchange = (e) => { const f = e.target.files[0]; e.target.value = ''; if (f) elegirMedio(f); };
  $('archivoShader').onchange = (e) => { const fs = [...e.target.files]; e.target.value = ''; if (fs.length) cargarArchivosShader(fs); };
  conectarParametros();
  $('mallaMenos').onclick = () => cambiarMalla(-1);
  $('mallaMas').onclick = () => cambiarMalla(1);
  $('difu').oninput = (e) => { const s = seleccionada(); if (!s) return; pasoAgrupado('difu:' + s.id); s.difuminado = +e.target.value; cambio({ panel: false }); };
  document.querySelectorAll('[data-empuje]').forEach((b) => {
    b.onclick = () => { const [dx, dy] = b.dataset.empuje.split(',').map(Number); empujar(dx * paso, dy * paso); };
  });
  $('paso').onclick = () => { paso = paso === 1 ? 10 : 1; pintarPanel(); };
  $('archivoFondo').onchange = (e) => { const f = e.target.files[0]; e.target.value = ''; if (f) elegirFondo(f); };
  $('quitarFondo').onclick = () => { fondo = null; localStorage.removeItem(CLAVE_FONDO); };
  $('opFondo').oninput = (e) => { pasoAgrupado('fondo'); estado.fondoOpacidad = +e.target.value; cambio({ panel: false }); };
  $('bSoldar').onclick = () => { marcarPaso(); estado.soldar = !estado.soldar; cambio(); };
  $('bPrueba').onclick = () => { marcarPaso(); estado.patronPrueba = !estado.patronPrueba; cambio(); };
  $('resolucion').onchange = (e) => {
    const [w, h] = e.target.value.split('×').map(Number);
    marcarPaso();
    estado.superficies.forEach((s) => escalar(s, w / estado.res[0], h / estado.res[1]));
    estado.res = [w, h];
    acomodar();
    cambio();
  };
  $('bVentana').onclick = () => window.open('?salida', 'mapiko-salida', 'popup,width=960,height=540');
  $('bSoloSalida').onclick = alternarSoloSalida;
  $('bExportar').onclick = () => {
    const datos = JSON.stringify({ formato: 'mapiko-mapeo', version: 1, ...estado }, null, 2);
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([datos], { type: 'application/json' }));
    a.download = 'mapeo.json';
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  };
  $('archivoMapeo').onchange = async (e) => {
    const f = e.target.files[0];
    e.target.value = '';
    if (!f) return;
    try {
      const d = JSON.parse(await f.text());
      if (!Array.isArray(d.superficies)) throw new Error('no trae superficies');
      marcarPaso();
      const { formato, version, ...resto } = d;
      estado = { ...estadoNuevo(), ...resto };
      sel = null;
      acomodar();
      cambio();
      avisar('Mapeo importado');
    } catch (err) { avisar('Ese archivo no es un mapeo de Mapiko: ' + err.message); }
  };
  $('bBorrarTodo').onclick = () => {
    if (!estado.superficies.length || !confirm('¿Quitar todas las superficies? Se puede deshacer.')) return;
    marcarPaso();
    estado.superficies = [];
    sel = null;
    cambio();
  };

  // Doble toque para salir de "Ver solo la salida".
  let ultimoToque = 0;
  $('app').addEventListener('pointerdown', () => {
    if (!soloSalida) return;
    const t = performance.now();
    if (t - ultimoToque < 400) alternarSoloSalida();
    ultimoToque = t;
  });

  addEventListener('keydown', (e) => {
    if (['INPUT', 'SELECT', 'TEXTAREA'].includes(e.target.tagName)) return;
    const cmd = e.ctrlKey || e.metaKey, tecla = e.key.toLowerCase();
    if (cmd && (tecla === 'y' || (tecla === 'z' && e.shiftKey))) { e.preventDefault(); rehacer(); return; }
    if (cmd && tecla === 'z') { e.preventDefault(); deshacer(); return; }
    const fl = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }[e.key];
    if (fl) { e.preventDefault(); const p = e.shiftKey ? 10 : 1; empujar(fl[0] * p, fl[1] * p); return; }
    if (e.key === 'Tab' && seleccionada()) { e.preventDefault(); siguientePunto(e.shiftKey ? -1 : 1); return; }
    if (e.key === 'Escape') { if (soloSalida) alternarSoloSalida(); else { sel = null; pintarPanel(); } return; }
    if ((e.key === 'Delete' || e.key === 'Backspace') && seleccionada()) { e.preventDefault(); accion('borrar', seleccionada()); }
  });
}

let tAviso = 0;
function avisar(texto, ms = 2400) {
  const a = $('aviso');
  a.textContent = texto;
  a.classList.add('ver');
  clearTimeout(tAviso);
  tAviso = setTimeout(() => a.classList.remove('ver'), ms);
}

// ---------- Arranque ----------
if (MODO_SALIDA) {
  // La ventana de salida arranca con el último mapeo guardado y luego sigue al editor en vivo.
  document.body.classList.add('salida');
  document.title = 'Mapiko · salida';
  canal?.addEventListener('message', (ev) => {
    const d = ev.data;
    if (d.tipo === 'estado') {
      const otraRes = d.estado.res.join() !== estado.res.join();
      estado = d.estado;
      if (otraRes) acomodar();
    } else if (d.tipo === 'medio' && !medios.has(d.id)) crearMedio(d.id, d.archivo);
    else if (d.tipo === 'shader') registrarShader(d.id, d.def);
  });
  canal?.postMessage({ tipo: 'hola' });
  document.addEventListener('pointerdown', () => {
    const el = document.documentElement;
    (el.requestFullscreen || el.webkitRequestFullscreen)?.call(el)?.catch?.(() => {});
    mantenerDespierto();
  });
  avisar('Toca para pantalla completa', 3500);
  addEventListener('resize', acomodar);
} else {
  canal?.addEventListener('message', (ev) => {
    if (ev.data.tipo !== 'hola') return;
    canal.postMessage({ tipo: 'estado', estado });
    for (const [id, m] of medios) canal.postMessage({ tipo: 'medio', id, archivo: m.archivo });
    for (const [id, d] of biblioteca) {
      if (!d.incluido) canal.postMessage({ tipo: 'shader', id, def: { nombre: d.nombre, fs: d.fs, vs: d.vs, imagenes: d.imagenes } });
    }
  });
  conectarPanel();
  const f = localStorage.getItem(CLAVE_FONDO);
  if (f) ponerFondo(f);
  new ResizeObserver(acomodar).observe($('escenario'));
}
acomodar();
pintarPanel();
cargarBiblioteca();
requestAnimationFrame(cuadro);
