// GENERATORS de los Materials de MadMapper: valores que se calculan en el CPU cada cuadro y llegan al
// shader como un uniform float. Comportamiento según MaterialsDoc.md (madmappersoftware/MadMapper-Materials).
// Lo que la documentación no dice (shaper, Noise, el ritmo del damper) es una aproximación.

const FORMAS = ['Smooth', 'In', 'Out', 'Linear', 'Cut', 'Noise'];

function ruido(t) { // ruido suave de valor en 1D, entre 0 y 1
  const i = Math.floor(t), f = t - i, h = (n) => { const x = Math.sin(n * 127.1) * 43758.5453; return x - Math.floor(x); };
  const s = f * f * (3 - 2 * f);
  return h(i) * (1 - s) + h(i + 1) * s;
}

export function forma(nombre, t) {
  const f = t - Math.floor(t);
  switch (String(nombre).toLowerCase()) {
    case 'in': return f;
    case 'out': return 1 - f;
    case 'linear': return 1 - Math.abs(2 * f - 1);
    case 'cut': return f < 0.5 ? 0 : 1;
    case 'noise': case 'random': return ruido(t);
    default: return 0.5 - 0.5 * Math.cos(2 * Math.PI * t); // Smooth
  }
}

// Velocidad de time_base: curva con signo, reversa, y BPM (cuantizada a potencias de 2 del pulso si bpm_sync).
function velocidad(P, leer, bpm) {
  let s = leer(P.speed, 1);
  s = Math.sign(s) * Math.abs(s) ** leer(P.speed_curve, 1);
  if (leer(P.reverse, 0)) s = -s;
  if (leer(P.bpm_sync, 0)) {
    if (s === 0) return 0;
    const q = 2 ** Math.max(-6, Math.min(5, Math.round(Math.log2(Math.abs(s)))));
    return Math.sign(s) * q * bpm / 60;
  }
  if (leer(P.link_speed_to_global_bpm, 0)) s *= bpm / 120;
  return s;
}

function baseDeTiempo(st, P, leer, dt, g) {
  if (leer(P.reset, 0)) { st.interno = 0; st.v = 0; st.acum = 0; }
  if (leer(P.active, 1)) st.interno = (st.interno ?? 0) + velocidad(P, leer, g.bpm) * dt;
  const strob = leer(P.strob, 0);
  if (strob > 0) {
    st.acum = (st.acum ?? 0) + dt;
    if (st.v === undefined || st.acum >= strob) { st.acum %= strob; st.v = st.interno ?? 0; }
  } else st.v = st.interno ?? 0;
  return st.v;
}

// Sigue a un valor de entrada en `duracion` segundos con una curva k -> [0, 1].
function filtroHacia(st, x, duracion, dt, curva) {
  if (st.hasta === undefined) { st.desde = st.hasta = st.v = x; st.t = 0; }
  if (x !== st.hasta) { st.desde = st.v; st.hasta = x; st.t = 0; }
  st.t += dt;
  const k = duracion > 0 ? Math.min(1, st.t / duracion) : 1;
  st.v = st.desde + (st.hasta - st.desde) * curva(k);
  return st.v;
}

const TIPOS = {
  time_base: baseDeTiempo,
  animator(st, P, leer, dt, g) { return forma(g.texto(P.shape, 'Smooth', FORMAS), baseDeTiempo(st, P, leer, dt, g)); },
  shaper(st, P, leer, dt, g) {
    const x = leer(P.input_value, 0);
    return leer(P.active, 1) ? forma(g.texto(P.shape, 'Smooth', FORMAS), x) : x;
  },
  pass_thru(st, P, leer) { return leer(P.input_value, 0); },
  damper(st, P, leer, dt) {
    const x = leer(P.input_value, 0), dureza = leer(P.hardness, 0.1), amort = leer(P.damping, 0.8);
    if (st.v === undefined) { st.v = x; st.vel = 0; }
    const f = Math.min(dt, 0.25) * 60; // pensado para 60 cuadros por segundo
    st.vel = (st.vel + (x - st.v) * dureza * f) * amort ** f;
    st.v += st.vel * f;
    return st.v;
  },
  adsr(st, P, leer, dt) {
    const x = leer(P.input_value, 0);
    st.v ??= x;
    const ritmo = (a) => Math.max(0.1, 10 * (1 - (0.01 + a * 0.99)) ** 3) * dt;
    if (x > st.v) {
      st.bajando = 0;
      const a = leer(P.attack, 0);
      st.v = a === 0 ? x : Math.min(x, st.v + ritmo(a));
    } else if (x < st.v) {
      st.bajando = (st.bajando ?? 0) + dt;
      if (st.bajando >= leer(P.decay, 0)) {
        const r = leer(P.release, 0);
        st.v = r === 0 ? x : Math.max(x, st.v - ritmo(r));
      }
    }
    return st.v;
  },
  linear_filter(st, P, leer, dt) { return filtroHacia(st, leer(P.input_value, 0), leer(P.duration, 0), dt, (k) => k); },
  ease_filter(st, P, leer, dt, g) {
    const c = Math.max(1, leer(P.curve, 2)), tipo = g.texto(P.type, 'EaseInOut').toLowerCase();
    const curva = tipo === 'easein' ? (k) => k ** c
      : tipo === 'easeout' ? (k) => 1 - (1 - k) ** c
      : (k) => (k < 0.5 ? 0.5 * (2 * k) ** c : 1 - 0.5 * (2 - 2 * k) ** c);
    return filtroHacia(st, leer(P.input_value, 0), leer(P.duration, 0), dt, curva);
  },
  multiplier(st, P, leer) { return leer(P.value1, 1) * leer(P.value2, 1) * leer(P.value3, 1) * leer(P.value4, 1); },
  incrementer(st, P, leer) {
    if (leer(P.reset, 0)) st.v = 0;
    const mas = !!leer(P.increment, 0), menos = !!leer(P.decrement, 0);
    st.v = (st.v ?? 0) + (mas && !st.mas ? 1 : 0) - (menos && !st.menos ? 1 : 0);
    st.mas = mas;
    st.menos = menos;
    return st.v;
  },
};
TIPOS.adr = TIPOS.adsr;
TIPOS.shape_generator = TIPOS.animator;

export class Generadores {
  // defs: [{ NAME, TYPE, PARAMS }]; entradas: las INPUTS ya analizadas (para leer etiquetas de los "long").
  constructor(defs, entradas = []) {
    this.defs = defs;
    this.porNombre = new Map(entradas.map((e) => [e.NAME, e]));
    this.estado = new Map(defs.map((d) => [d.NAME, {}]));
    this.valores = Object.fromEntries(defs.map((d) => [d.NAME, 0]));
    this.desconocidos = defs.filter((d) => !TIPOS[d.TYPE]).map((d) => d.TYPE);
    this.bpm = 120;
    this.tiempo = 0;
  }

  // Canales de MadMapper que tienen sentido sin el resto del programa.
  canal(url) {
    const u = url.toLowerCase();
    if (u.endsWith('/bpm/bpm')) return this.bpm;
    if (u.endsWith('/bpm/bpmpos')) return this.tiempo * this.bpm / 60;
    return 0;
  }

  // Un parámetro de texto (shape, type) puede venir escrito o de un "long" con etiquetas.
  texto(p, porDefecto, lista = null) {
    if (p === undefined || p === null) return porDefecto;
    const e = this.porNombre.get(p);
    if (e) {
      const v = this.entradas?.[p];
      if (e.LABELS) return String(e.LABELS[e.VALUES.indexOf(v)] ?? e.LABELS[0] ?? porDefecto);
      return lista?.[Math.round(+v || 0)] ?? porDefecto;
    }
    if (typeof p === 'number') return lista?.[Math.round(p)] ?? porDefecto;
    return String(p);
  }

  // dt en segundos; entradas: { NOMBRE: valor } de las INPUTS. Devuelve { NOMBRE: número }.
  paso(dt, entradas) {
    dt = Math.max(0, Math.min(dt, 0.25));
    this.tiempo += dt;
    this.entradas = entradas;
    const leer = (p, porDefecto) => {
      if (p === undefined || p === null || p === '') return porDefecto;
      if (typeof p === 'number') return p;
      if (typeof p === 'boolean') return +p;
      const s = String(p);
      if (s in this.valores) return this.valores[s];
      if (s in entradas) {
        const v = entradas[s];
        return typeof v === 'boolean' ? +v : Array.isArray(v) ? +v[0] || 0 : +v || 0;
      }
      if (s.startsWith('/')) return this.canal(s);
      if (/^true$/i.test(s)) return 1;
      if (/^false$/i.test(s)) return 0;
      const n = parseFloat(s);
      return Number.isNaN(n) ? porDefecto : n;
    };
    for (const d of this.defs) {
      const f = TIPOS[d.TYPE];
      const v = f ? f(this.estado.get(d.NAME), d.PARAMS || {}, leer, dt, this) : 0;
      this.valores[d.NAME] = Number.isFinite(v) ? v : 0;
    }
    return this.valores;
  }
}
