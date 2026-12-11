// Cargador de shaders ISF (Interactive Shader Format, isf.video) y de Materials de MadMapper para WebGL2.
// Toma un archivo .fs tal cual (encabezado JSON + GLSL de escritorio) y lo traduce a GLSL ES 3.00.
// En la app nativa este paso lo hará una traducción a Metal; el análisis del encabezado es el mismo.
// Formato de MadMapper: MaterialsDoc.md y MadMapperSurfaceFxDoc.md en github.com/madmappersoftware/MadMapper-Materials.

import { Generadores } from './generadores.js';
import { erroresDelLog, nombresEnteros, flotarLiterales, envolverEnteros, izarGlobal, flotarMacros } from './reparar.js';

const LIBRERIAS_REPARADAS = new Map(); // texto original de un .glsl incluido -> versión que ya compiló en GLSL ES

const TIPOS_UNIFORM = {
  float: 'float', bool: 'bool', long: 'int', int: 'int', event: 'bool', color: 'vec4', point2d: 'vec2',
  floatrange: 'vec2', image: 'sampler2D', audio: 'sampler2D', audiofft: 'sampler2D', curve: 'sampler2D',
};
const TIPOS_IMAGEN = new Set(['image', 'audio', 'audiofft', 'curve']);
export const FX_MEDIO = 'fx_medio_mapiko'; // la entrada "image" que recibe el medio de la superficie en un Surface FX

// ---------- Análisis (sin WebGL: se prueba en Node) ----------

// Los encabezados de MadMapper no siempre son JSON estricto: comas de más o de menos entre objetos,
// comentarios, números como "360." o ".5", True/False, comillas simples, barras invertidas sueltas,
// saltos de línea dentro de los textos y texto suelto después de cerrar el objeto.
export function jsonTolerante(texto) {
  try { return JSON.parse(texto); } catch {}
  let out = '', i = 0, prof = 0;
  const n = texto.length;
  const ultimo = () => out.trimEnd().slice(-1);
  const abrir = () => { if (out.trimEnd().length && '}]"'.includes(ultimo())) out += ','; };
  while (i < n) {
    const c = texto[i];
    if (c === '"' || c === "'") {
      let j = i + 1;
      while (j < n && texto[j] !== c) j += texto[j] === '\\' ? 2 : 1;
      abrir();
      const dentro = texto.slice(i + 1, j)
        .replace(/\\(?!["\\/bfnrtu'])/g, '\\\\').replace(/\\'/g, "'")
        .replace(c === "'" ? /"/g : /(?!)/, '\\"')
        .replace(/\r/g, '').replace(/\n/g, '\\n').replace(/\t/g, '\\t');
      out += '"' + dentro + '"';
      i = j + 1;
    } else if (c === '/' && texto[i + 1] === '/') {
      while (i < n && texto[i] !== '\n') i++;
    } else if (c === '/' && texto[i + 1] === '*') {
      const k = texto.indexOf('*/', i + 2);
      i = k < 0 ? n : k + 2;
    } else if (c === '}' || c === ']') {
      out = out.replace(/,\s*$/, '') + c;
      i++;
      if (--prof === 0) break;
    } else if (c === '{' || c === '[') {
      abrir();
      out += c;
      i++;
      prof++;
    } else if (/[-+.\d]/.test(c)) {
      const m = texto.slice(i).match(/^[-+]?(\d*)(\.?)(\d*)([eE][-+]?\d+)?[fF]?/);
      const [, ent, punto, dec, exp = ''] = m;
      out += (c === '-' ? '-' : '') + (ent || '0') + (punto ? '.' + (dec || '0') : '') + exp;
      i += m[0].length || 1;
    } else if (/[A-Za-z_]/.test(c)) {
      const w = texto.slice(i).match(/^\w+/)[0];
      out += /^(true|false|null)$/i.test(w) ? w.toLowerCase() : JSON.stringify(w);
      i += w.length;
    } else { out += c; i++; }
  }
  return JSON.parse(out);
}

// Las claves se escriben en mayúsculas o no ("Label", "LABEL"): se normalizan a mayúsculas.
const mayus = (o) => (o && typeof o === 'object' && !Array.isArray(o) ? Object.fromEntries(Object.entries(o).map(([k, v]) => [k.toUpperCase(), v])) : o);
const minus = (o) => (o && typeof o === 'object' ? Object.fromEntries(Object.entries(o).map(([k, v]) => [k.toLowerCase(), v])) : {});
const comoBool = (v) => (typeof v === 'string' ? /^(true|1|yes)$/i.test(v.trim()) : !!v);
const par = (v, d) => (Array.isArray(v) ? [+v[0] || 0, +(v[1] ?? v[0]) || 0] : v === undefined ? d : [+v || 0, +v || 0]);

function normalizarEntrada(original) {
  const e = mayus(original);
  e.tipo = String(e.TYPE || '').toLowerCase();
  e.banderas = new Set(String(e.FLAGS || '').toLowerCase().split(',').map((s) => s.trim()).filter(Boolean));
  if (typeof e.LABEL === 'string') e.LABEL = e.LABEL.replace(/\//g, ' › ');
  if (e.tipo === 'bool') {
    if (e.DEFAULT !== undefined) e.DEFAULT = comoBool(e.DEFAULT);
    if (e.banderas.has('trigger')) e.tipo = 'event'; // botón momentáneo: verdadero un solo cuadro
  }
  // MadMapper escribe los "long" con VALUES de texto (las etiquetas) y el shader recibe el índice.
  if (e.tipo === 'long' && Array.isArray(e.VALUES) && e.VALUES.some((v) => typeof v === 'string' && Number.isNaN(+v))) {
    e.LABELS = e.VALUES.map(String);
    e.VALUES = e.LABELS.map((_, i) => i);
    if (typeof e.DEFAULT === 'string') e.DEFAULT = Math.max(0, e.LABELS.findIndex((l) => l.toLowerCase() === e.DEFAULT.toLowerCase()));
  }
  if ((e.tipo === 'long' || e.tipo === 'int') && e.DEFAULT !== undefined) e.DEFAULT = Math.round(+e.DEFAULT || 0);
  if (e.tipo === 'float' && e.DEFAULT !== undefined) e.DEFAULT = +e.DEFAULT || 0;
  if (e.tipo === 'point2d') { e.DEFAULT = par(e.DEFAULT, undefined); e.MIN = par(e.MIN, undefined); e.MAX = par(e.MAX, undefined); }
  if (e.tipo === 'floatrange') e.DEFAULT = par(e.DEFAULT, [e.MIN ?? 0, e.MAX ?? 1]);
  if (e.tipo === 'color' && Array.isArray(e.DEFAULT)) e.DEFAULT = [0, 1, 2, 3].map((i) => +(e.DEFAULT[i] ?? 1));
  e.oculta = e.banderas.has('hidden');
  e.comoDefine = e.banderas.has('generate_as_define');
  return e;
}

// Qué clase de archivo es: un ISF normal, un Material de MadMapper, un Surface FX o un Material de láser.
function clase(meta, glsl) {
  const sinComentarios = glsl.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
  const tieneMain = /\bvoid\s+main\s*\(/.test(sinComentarios);
  if (/laser/i.test(String(meta.RESOURCE_TYPE || '')) || /\blaserMaterialFunc\s*\(/.test(sinComentarios)) return 'laser';
  if (!tieneMain && /\bmaterialColorForPixel\s*\(/.test(sinComentarios)) return 'material';
  if (!tieneMain && /\bfxColorForPixel\s*\(/.test(sinComentarios)) return 'fx';
  return 'isf';
}

export function parsearISF(fuente) {
  // El encabezado es el primer comentario /* ... */ que empieza con "{"; algunos archivos traen otros comentarios antes.
  const m = fuente.match(/\/\*(\s*\{[\s\S]*?)\*\//);
  if (!m) throw new Error('No tiene el encabezado JSON de ISF ( /* { ... } */ al inicio)');
  let meta;
  try { meta = jsonTolerante(m[1]); } catch (e) { throw new Error('El encabezado JSON no es válido: ' + e.message); }
  if (!meta || typeof meta !== 'object' || Array.isArray(meta)) throw new Error('El encabezado no es un objeto JSON');
  meta = mayus(meta);
  const glsl = fuente.slice(m.index + m[0].length);
  const tipo = clase(meta, glsl);
  if (tipo === 'laser') throw new Error('Es un Material de láser de MadMapper: dibuja trazos para un láser, no pixeles. Mapiko todavía no tiene salida de láser.');
  const entradas = (Array.isArray(meta.INPUTS) ? meta.INPUTS : []).map(normalizarEntrada);
  if (tipo === 'fx') entradas.unshift(normalizarEntrada({ NAME: FX_MEDIO, TYPE: 'image', LABEL: 'Medio de entrada' }));
  for (const e of entradas) {
    if (!e.NAME || !/^[A-Za-z_]\w*$/.test(e.NAME)) throw new Error('Una entrada no tiene un NAME válido');
    if (!TIPOS_UNIFORM[e.tipo]) throw new Error(`Tipo de entrada desconocido: ${e.TYPE} (${e.NAME})`);
  }
  // Los Materials y FX de MadMapper no tienen varios pases; los ISF sí.
  let pases = tipo === 'isf' && Array.isArray(meta.PASSES) && meta.PASSES.length ? meta.PASSES : [{}];
  pases = pases.map(mayus);
  // IMPORTED puede venir como objeto { nombre: { PATH } } (ISF 2) o como lista [{ NAME, PATH }] (ISF 1 y MadMapper).
  let importados = meta.IMPORTED || {};
  if (!Array.isArray(importados)) importados = Object.entries(importados).map(([NAME, v]) => ({ NAME, ...v }));
  importados = importados.map(mayus);
  for (const i of importados) {
    const t = String(i.TYPE || '2d').toLowerCase();
    if (t !== '2d') throw new Error(`La imagen importada ${i.NAME} es una textura ${i.TYPE}: Mapiko todavía no carga texturas cúbicas ni 3D.`);
  }
  const generadores = (Array.isArray(meta.GENERATORS) ? meta.GENERATORS : []).map((g) => {
    const d = mayus(g);
    if (!d.NAME || !/^[A-Za-z_]\w*$/.test(d.NAME)) throw new Error('Un generador no tiene un NAME válido');
    return { NAME: d.NAME, TYPE: String(d.TYPE || '').toLowerCase(), PARAMS: minus(d.PARAMS || d.FILTERS) };
  });
  const ras = mayus(meta.RASTERISATION_SETTINGS) || {}, ren = mayus(meta.RENDER_SETTINGS) || {};
  const ajustes = {
    ultimoCuadro: comoBool(ras.REQUIRES_LAST_FRAME) || /\bmm_LastFrame\b/.test(glsl),
    limitar: ren.CLAMP_MATERIAL_OUTPUT === undefined ? true : comoBool(ren.CLAMP_MATERIAL_OUTPUT),
  };
  const lineaGLSL = fuente.slice(0, m.index + m[0].length).split('\n').length; // línea del archivo donde empieza el GLSL
  return { meta, tipo, entradas, pases, importados, generadores, ajustes, glsl, lineaGLSL };
}

export function valoresPorDefecto(entradas) {
  const v = {};
  for (const e of entradas) {
    if (TIPOS_IMAGEN.has(e.tipo) && e.tipo !== 'curve') continue;
    if (e.tipo === 'event') v[e.NAME] = false;
    else if (e.DEFAULT !== undefined) v[e.NAME] = Array.isArray(e.DEFAULT) ? [...e.DEFAULT] : e.DEFAULT;
    else v[e.NAME] = { float: 0, bool: false, long: e.VALUES?.[0] ?? 0, int: e.MIN ?? 0, color: [1, 1, 1, 1], point2d: [0, 0], floatrange: [0, 1], curve: [0, 0, 1, 1] }[e.tipo];
  }
  return v;
}

// generate_as_define: el valor elegido se vuelve "#define NOMBRE_IS_Valor" (cambiarlo recompila el shader).
export function definesDe(isf, valores) {
  const lineas = [];
  for (const e of isf.entradas) {
    if (!e.comoDefine) continue;
    const v = valores[e.NAME] ?? e.DEFAULT;
    let texto;
    if (e.tipo === 'bool' || e.tipo === 'event') texto = v ? 'true' : 'false';
    else if (e.LABELS) texto = e.LABELS[e.VALUES.indexOf(+v)] ?? e.LABELS[0];
    else texto = String(v);
    lineas.push(`#define ${e.NAME}_IS_${String(texto).replace(/\W/g, '_')}`);
  }
  return lineas.join('\n');
}

// Resuelve #include "archivo.glsl" con un mapa { nombre: texto } (sin distinguir mayúsculas).
// Cada archivo incluido recibe su número de fuente en #line para que los errores digan de qué archivo son.
// lineaInicial: en qué línea del archivo empieza `src` (el GLSL de un .fs empieza después del encabezado).
// Devuelve también `claves`: la clave en minúsculas de cada fuente incluida, para poder repararla.
export function expandirIncludes(src, incluidos = {}, archivos = ['el archivo'], lineaInicial = 1) {
  const mapa = new Map(Object.entries(incluidos).map(([k, v]) => [nombreIncluido(k), v]));
  const vistos = new Set(), claves = [null];
  const expandir = (texto, num, base) => texto.split('\n').map((linea, i) => {
    const m = linea.match(/^\s*#\s*include\s+["<]([^">]+)[">]/);
    if (!m) return linea;
    const clave = nombreIncluido(m[1]);
    if (!mapa.has(clave)) throw new Error(`Falta el archivo incluido ${m[1].split(/[\\/]/).pop()}: elígelo junto con el .fs`);
    if (vistos.has(clave)) return '';
    vistos.add(clave);
    const n = archivos.push(m[1].split(/[\\/]/).pop()) - 1;
    claves[n] = clave;
    return `#line 1 ${n}\n${expandir(mapa.get(clave), n, 1)}\n#line ${base + i + 1} ${num}`;
  }).join('\n');
  return { src: expandir(src, 0, lineaInicial), archivos, claves };
}
export const nombreIncluido = (ruta) => String(ruta).split(/[\\/]/).pop().toLowerCase();

// Curva de MadMapper ([x0, y0, x1, y1, ...]) muestreada con Catmull-Rom en `n` valores entre 0 y 1.
export function muestrearCurva(puntos, n = 256) {
  const p = [];
  for (let i = 0; i + 1 < (puntos?.length || 0); i += 2) p.push([+puntos[i], +puntos[i + 1]]);
  p.sort((a, b) => a[0] - b[0]);
  if (!p.length) p.push([0, 0], [1, 1]);
  const out = new Float32Array(n);
  for (let k = 0; k < n; k++) {
    const x = k / (n - 1);
    let y;
    if (x <= p[0][0]) y = p[0][1];
    else if (x >= p[p.length - 1][0]) y = p[p.length - 1][1];
    else {
      let i = 0;
      while (p[i + 1][0] < x) i++;
      const y1 = p[i][1], y2 = p[i + 1][1], y0 = p[i - 1]?.[1] ?? 2 * y1 - y2, y3 = p[i + 2]?.[1] ?? 2 * y2 - y1;
      const t = (x - p[i][0]) / (p[i + 1][0] - p[i][0] || 1);
      y = 0.5 * (2 * y1 + (-y0 + y2) * t + (2 * y0 - 5 * y1 + 4 * y2 - y3) * t * t + (-y0 + 3 * y1 - 3 * y2 + y3) * t * t * t);
    }
    out[k] = Math.max(0, Math.min(1, y));
  }
  return out;
}

// Reemplaza llamadas tipo NOMBRE(a, b) respetando paréntesis anidados.
function reemplazarLlamadas(src, nombre, fn) {
  const re = new RegExp('\\b' + nombre + '\\s*\\(', 'g');
  let out = '', i = 0, m;
  while ((m = re.exec(src))) {
    let j = re.lastIndex, prof = 1, ini = j;
    const args = [];
    for (; j < src.length; j++) {
      const c = src[j];
      if (c === '(') prof++;
      else if (c === ')') { if (--prof === 0) break; }
      else if (c === ',' && prof === 1) { args.push(src.slice(ini, j)); ini = j + 1; }
    }
    if (prof !== 0) throw new Error(`Paréntesis sin cerrar en ${nombre}`);
    args.push(src.slice(ini, j));
    out += src.slice(i, m.index) + fn(args.map((a) => traducirMacros(a.trim())));
    i = j + 1;
    re.lastIndex = i;
  }
  return out + src.slice(i);
}

export function traducirMacros(src) {
  src = reemplazarLlamadas(src, 'IMG_SIZE', ([img]) => `_${img}_imgSize`);
  src = reemplazarLlamadas(src, 'IMG_NORM_THIS_PIXEL', ([img]) => `texture(${img}, isf_FragNormCoord)`);
  src = reemplazarLlamadas(src, 'IMG_THIS_NORM_PIXEL', ([img]) => `texture(${img}, isf_FragNormCoord)`);
  src = reemplazarLlamadas(src, 'IMG_THIS_PIXEL', ([img]) => `texture(${img}, isf_FragNormCoord)`);
  src = reemplazarLlamadas(src, 'IMG_NORM_PIXEL_LOD', ([img, c, lod]) => `textureLod(${img}, ${c}, float(${lod}))`);
  src = reemplazarLlamadas(src, 'IMG_TEXEL_FETCH', ([img, c, lod]) => `texelFetch(${img}, ${c}, int(${lod ?? 0}))`);
  src = reemplazarLlamadas(src, 'IMG_NORM_PIXEL', ([img, c]) => `texture(${img}, ${c})`);
  src = reemplazarLlamadas(src, 'IMG_PIXEL', ([img, c]) => `texture(${img}, (${c}) / _${img}_imgSize)`);
  // Surface FX de MadMapper: leen el medio de la superficie.
  src = reemplazarLlamadas(src, 'FX_IMG_SIZE', () => `_${FX_MEDIO}_imgSize`);
  src = reemplazarLlamadas(src, 'FX_NORM_PIXEL_LOD', ([c, lod]) => `textureLod(${FX_MEDIO}, ${c}, float(${lod}))`);
  src = reemplazarLlamadas(src, 'FX_TEXEL_FETCH', ([c, lod]) => `texelFetch(${FX_MEDIO}, ${c}, int(${lod ?? 0}))`);
  src = reemplazarLlamadas(src, 'FX_NORM_PIXEL', ([c]) => `texture(${FX_MEDIO}, ${c})`);
  return src;
}

// GLSL de escritorio (1.20 de ISF o 1.50 de MadMapper) a GLSL ES 3.00. No cambia el número de líneas.
function modernizar(src, etapa) {
  return src
    .replace(/^[ \t]*#version.*$/gm, '')
    .replace(/\btexture2DRect\s*\(/g, 'texture(')
    .replace(/\btexture2D\s*\(/g, 'texture(')
    .replace(/\btexture2DLod\s*\(/g, 'textureLod(')
    .replace(/\bgl_FragColor\b/g, 'isf_FragColor')
    .replace(/\bgl_FragData\s*\[\s*0\s*\]/g, 'isf_FragColor')
    .replace(/\bvv_FragNormCoord\b/g, 'isf_FragNormCoord')
    .replace(/\bvv_vertShaderInit\b/g, 'isf_vertShaderInit')
    .replace(/\bvarying\b/g, etapa === 'vertice' ? 'out' : 'in')
    .replace(/\battribute\b/g, 'in');
}

function declaraciones(isf) {
  const lineas = [
    'uniform int PASSINDEX;', 'uniform vec2 RENDERSIZE;', 'uniform float TIME;', 'uniform float TIMEDELTA;',
    'uniform vec4 DATE;', 'uniform int FRAMEINDEX;', 'uniform float CLOCK_TIME;',
  ];
  const imagen = (n) => lineas.push(`uniform sampler2D ${n};`, `uniform vec2 _${n}_imgSize;`, `uniform vec4 _${n}_imgRect;`, `uniform bool _${n}_flip;`);
  for (const e of isf.entradas) {
    if (TIPOS_IMAGEN.has(e.tipo)) imagen(e.NAME);
    else lineas.push(`uniform ${TIPOS_UNIFORM[e.tipo]} ${e.NAME};`);
  }
  for (const i of isf.importados) imagen(i.NAME);
  for (const p of isf.pases) if (p.TARGET && !isf.entradas.some((e) => e.NAME === p.TARGET)) imagen(p.TARGET);
  for (const g of isf.generadores) lineas.push(`uniform float ${g.NAME};`);
  if (isf.tipo !== 'isf') lineas.push('uniform sampler2D mm_LastFrame;', '#define SURFACE_IS_quad');
  return [...new Set(lineas)].join('\n');
}

export const VERTICE_POR_DEFECTO = 'void main() { isf_vertShaderInit(); }';

// main() para lo que no es un ISF normal: MadMapper no les pide main a sus Materials ni a sus FX.
function envoltura(isf, etapa, src) {
  if (etapa === 'vertice') {
    if (isf.tipo === 'isf') return '';
    const m = src.match(/\bmaterialVsFunc\s*\(([^)]*)\)/);
    if (isf.tipo !== 'material' || !m) return 'void main() { isf_vertShaderInit(); }';
    const params = m[1].split(',').filter((x) => x.trim()).length;
    return `void main() { isf_vertShaderInit(); materialVsFunc(${params > 1 ? 'isf_FragNormCoord, isf_FragNormCoord' : 'isf_FragNormCoord'}); }`;
  }
  if (isf.tipo === 'material') {
    return `void main() { vec4 c = materialColorForPixel(isf_FragNormCoord); isf_FragColor = ${isf.ajustes.limitar ? 'clamp(c, 0.0, 1.0)' : 'c'}; }`;
  }
  if (isf.tipo === 'fx') return 'void main() { isf_FragColor = fxColorForPixel(isf_FragNormCoord); }';
  return '';
}

// opciones: { vs, incluidos: { nombre: texto }, defines: '#define ...', lineaInicial, globales: { fragmento: [], vertice: [] } }
// Las líneas del archivo original se conservan con #line: la fuente 0 es el .fs (o el .vs), las demás son includes.
// `globales` son asignaciones que GLSL ES no deja en la declaración global: corren al inicio de main().
export function traducirISF(isf, opciones = {}) {
  if (typeof opciones === 'string' || opciones === null) opciones = { vs: opciones };
  const { vs = null, incluidos = {}, defines = '', lineaInicial = isf.lineaGLSL ?? 1, globales = {} } = opciones;
  const decl = declaraciones(isf);
  const cab = (etapa) => [
    '#version 300 es', 'precision highp float;', 'precision highp int;', 'precision highp sampler2D;',
    ...(etapa === 'vertice' ? ['in vec2 isf_Position;', 'out vec2 isf_FragNormCoord;'] : ['in vec2 isf_FragNormCoord;', 'out vec4 isf_FragColor;']),
    decl, defines,
    ...(etapa === 'vertice' ? ['void isf_vertShaderInit() {', '  gl_Position = vec4(isf_Position, 0.0, 1.0);', '  isf_FragNormCoord = isf_Position * 0.5 + 0.5;', '}'] : []),
  ].join('\n') + '\n';
  const armar = (etapa, fuente, inicio, nombre) => {
    const { src, archivos, claves } = expandirIncludes(fuente, incluidos, [nombre], inicio);
    let cuerpo = traducirMacros(modernizar(src, etapa));
    let fin = envoltura(isf, etapa, fuente);
    const asig = globales[etapa] || [];
    if (asig.length) {
      const init = `void _mapiko_globales() { ${asig.join(' ')} }`;
      // En la misma línea que main() para no mover la numeración del archivo.
      if (fin) fin = init + '\n' + fin.replace(/void main\(\) \{/, 'void main() { _mapiko_globales();');
      else cuerpo = cuerpo.replace(/\bvoid\s+main\s*\(\s*(void)?\s*\)\s*\{/, (m) => `${init} ${m} _mapiko_globales();`);
    }
    const cola = fin ? `\n#line 1 ${archivos.length}\n${fin}\n` : '\n';
    return { codigo: `${cab(etapa)}#line ${inicio} 0\n${cuerpo}${cola}`, archivos: [...archivos, 'el código que agrega Mapiko'], claves };
  };
  const vertFuente = vs ?? (isf.tipo === 'isf' ? VERTICE_POR_DEFECTO : '');
  const f = armar('fragmento', isf.glsl, lineaInicial, 'el .fs');
  const v = armar('vertice', vertFuente, 1, vs ? 'el .vs' : 'el vértice por defecto');
  return { frag: f.codigo, vert: v.codigo, archivosFrag: f.archivos, archivosVert: v.archivos, clavesFrag: f.claves, clavesVert: v.claves };
}

// Tamaños de pase: "$WIDTH/2.0", "floor($HEIGHT*0.5)", números, o variables de las entradas.
const FUNCIONES = ['floor', 'ceil', 'round', 'max', 'min', 'pow', 'sqrt', 'abs'];
export function evaluarTamano(expr, vars) {
  if (typeof expr === 'number') return expr;
  let s = String(expr).replace(/\$([A-Za-z_]\w*)/g, (_, n) => {
    if (!(n in vars)) throw new Error(`Variable desconocida en el tamaño de un pase: $${n}`);
    return '(' + Number(vars[n]) + ')';
  });
  if (!/^[\d\s+\-*/().,a-z]*$/i.test(s)) throw new Error('Expresión no permitida: ' + expr);
  s = s.replace(/[a-z]+/gi, (w) => {
    if (!FUNCIONES.includes(w)) throw new Error(`Función no permitida en un tamaño: ${w}`);
    return 'Math.' + w;
  });
  const r = Function('"use strict"; return (' + s + ');')();
  if (!Number.isFinite(r)) throw new Error('El tamaño no es un número: ' + expr);
  return r;
}

// Lleva los errores del compilador ("ERROR: fuente:línea:") a la línea y el archivo originales.
export function explicarError(log, archivos = ['el archivo']) {
  return log.replace(/ERROR:\s*(\d+):(\d+):/g, (_, f, n) => (+f === 0 ? `línea ${n}:` : `${archivos[+f] ?? 'archivo ' + f}, línea ${n}:`)).trim();
}

// ---------- Ejecución en WebGL2 ----------

export class ProgramaISF {
  // archivos: { fs, vs?, imagenes?: { NOMBRE: HTMLImageElement }, incluidos?: { 'MadCommon.glsl': texto } }
  constructor(gl, archivos) {
    this.gl = gl;
    this.archivos = archivos;
    this.isf = parsearISF(archivos.fs);
    // El encabezado JSON no llega al compilador: el GLSL empieza en la línea que sigue al "*/".
    this.lineaInicial = this.isf.lineaGLSL;
    this.programas = new Map(); // defines -> { programa, ubicaciones }
    this.actual = this.programaPara(definesDe(this.isf, valoresPorDefecto(this.isf.entradas)));
    this.generadores = new Generadores(this.isf.generadores, this.isf.entradas);
    this.flotante = !!gl.getExtension('EXT_color_buffer_float');
    this.objetivos = {}; // TARGET -> { lectura, escritura, w, h }
    this.salida = null;
    this.importados = {};
    for (const i of this.isf.importados) {
      const img = archivos.imagenes?.[i.NAME];
      if (img) this.importados[i.NAME] = { tex: texturaDeImagen(gl, img, undefined, i), w: img.naturalWidth || img.width, h: img.naturalHeight || img.height };
    }
    this.curvas = {}; // NOMBRE -> { tex, clave }
    this.vacia = texturaVacia(gl);
    this.cuadro = 0;
    this.tInicio = performance.now();
    this.tAnterior = this.tInicio;
    this.vao = cuadroCompleto(gl);
  }

  // Con generate_as_define cada combinación de valores es otro programa: se compilan cuando hacen falta.
  programaPara(defines) {
    if (this.programas.has(defines)) return this.programas.get(defines);
    const gl = this.gl;
    // Copias de las fuentes que se van reparando para GLSL ES (ver reparar.js).
    const f = this.fuentes ??= {
      fs: this.isf.glsl, vs: this.archivos.vs || null,
      inc: Object.fromEntries(Object.entries(this.archivos.incluidos || {}).map(([k, v]) => [nombreIncluido(k), LIBRERIAS_REPARADAS.get(v) ?? v])),
      globales: { fragmento: [], vertice: [] }, intentos: new Map(),
    };
    let vs, fs, ultimo;
    for (let ronda = 0; ronda < 24 && !fs; ronda++) {
      const t = traducirISF({ ...this.isf, glsl: f.fs }, { vs: f.vs, incluidos: f.inc, defines, lineaInicial: this.lineaInicial, globales: f.globales });
      try {
        vs = this.compilar(gl.VERTEX_SHADER, t.vert, t.archivosVert, 'vertice');
        try { fs = this.compilar(gl.FRAGMENT_SHADER, t.frag, t.archivosFrag, 'fragmento'); } catch (e) { gl.deleteShader(vs); throw e; }
      } catch (e) {
        if (!e.log) throw e;
        ultimo = e;
        if (!this.reparar(e.log, e.etapa, e.etapa === 'vertice' ? t.clavesVert : t.clavesFrag)) throw e;
      }
    }
    if (!fs) throw ultimo;
    const p = gl.createProgram();
    gl.attachShader(p, vs);
    gl.attachShader(p, fs);
    gl.bindAttribLocation(p, 0, 'isf_Position');
    gl.linkProgram(p);
    gl.deleteShader(vs);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) { const log = gl.getProgramInfoLog(p); gl.deleteProgram(p); throw new Error('No enlazó: ' + log); }
    const prog = { programa: p, ubicaciones: new Map() };
    this.programas.set(defines, prog);
    this.recordarReparaciones();
    return prog;
  }

  // Arregla las líneas que el compilador rechazó. Devuelve false si ya no hay nada que intentar.
  reparar(log, etapa, claves) {
    const f = this.fuentes;
    const leer = (c) => (c === '#fs' ? f.fs : c === '#vs' ? f.vs : f.inc[c]);
    const escribir = (c, t) => { if (c === '#fs') f.fs = t; else if (c === '#vs') f.vs = t; else f.inc[c] = t; };
    const enteros = nombresEnteros([f.fs, f.vs, ...Object.values(f.inc)]);
    for (const e of this.isf.entradas) if (e.tipo === 'long' || e.tipo === 'int') enteros.add(e.NAME);
    const candidatos = [flotarLiterales, (l) => envolverEnteros(l, enteros), (l) => envolverEnteros(flotarLiterales(l), enteros)];
    let cambio = false;
    const vistos = new Set();
    for (const er of erroresDelLog(log)) {
      const clave = er.fuente === 0 ? (etapa === 'vertice' ? '#vs' : '#fs') : claves[er.fuente];
      const id = `${clave}|${er.linea}`;
      if (!clave || !leer(clave) || vistos.has(id)) continue;
      vistos.add(id);
      const redeclarada = er.msg.match(/'(\w+)'\s*:\s*Name of a built-in function cannot be redeclared/);
      if (redeclarada) { // la función propia choca con una de GLSL ES (tanh, round...): se renombra
        const re = new RegExp(`\\b${redeclarada[1]}\\b`, 'g');
        for (const c of ['#fs', '#vs', ...Object.keys(f.inc)]) if (leer(c)) escribir(c, leer(c).replace(re, redeclarada[1] + '_propia'));
        cambio = true;
        continue;
      }
      const lineas = leer(clave).split('\n');
      const i = er.linea - (clave === '#fs' ? this.lineaInicial : 1);
      if (i < 0 || i >= lineas.length) continue;
      if (/global variable initializers must be constant/.test(er.msg)) {
        const r = izarGlobal(lineas, i);
        if (r) { escribir(clave, r.lineas.join('\n')); f.globales[etapa].push(r.asignacion); cambio = true; }
        continue;
      }
      const st = f.intentos.get(id) ?? { original: lineas[i], paso: 0 };
      f.intentos.set(id, st);
      let hecho = false;
      while (!hecho && st.paso < candidatos.length) {
        const nueva = candidatos[st.paso++](st.original);
        if (nueva !== lineas[i]) { lineas[i] = nueva; escribir(clave, lineas.join('\n')); cambio = hecho = true; }
      }
      if (!hecho && st.paso === candidatos.length) { // último intento: las macros que usa la línea
        st.paso++;
        const todas = { '#fs': f.fs, '#vs': f.vs, ...f.inc };
        for (const [c, t] of Object.entries(flotarMacros(st.original, todas))) { escribir(c, t); cambio = true; }
      }
    }
    return cambio;
  }

  // Lo que se reparó en las librerías compartidas (MadNoise...) sirve para el siguiente Material.
  recordarReparaciones() {
    for (const [clave, texto] of Object.entries(this.fuentes.inc)) {
      const original = Object.entries(this.archivos.incluidos || {}).find(([k]) => nombreIncluido(k) === clave)?.[1];
      if (original && original !== texto && !this.fuentes.globales.fragmento.length) LIBRERIAS_REPARADAS.set(original, texto);
    }
  }

  compilar(tipo, fuente, archivos, etapa) {
    const gl = this.gl;
    const sh = gl.createShader(tipo);
    gl.shaderSource(sh, fuente);
    gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
      const log = gl.getShaderInfoLog(sh);
      gl.deleteShader(sh);
      const e = new Error(`Error en el shader de ${etapa === 'vertice' ? 'vértice' : etapa}: ` + explicarError(log, archivos));
      Object.assign(e, { log, etapa });
      throw e;
    }
    return sh;
  }

  u(nombre) {
    const ub = this.actual.ubicaciones;
    if (!ub.has(nombre)) ub.set(nombre, this.gl.getUniformLocation(this.actual.programa, nombre));
    return ub.get(nombre);
  }

  asegurarObjetivo(obj, w, h, flotante) {
    if (obj && obj.w === w && obj.h === h) return obj;
    const gl = this.gl;
    if (obj) for (const b of [obj.lectura, obj.escritura]) if (b) { gl.deleteTexture(b.tex); gl.deleteFramebuffer(b.fbo); }
    const crear = () => crearBuffer(gl, w, h, flotante && this.flotante);
    return { w, h, lectura: crear(), escritura: crear() };
  }

  // Textura de 256×1 con la curva muestreada; se rehace solo si cambian los puntos.
  curva(nombre, puntos) {
    const clave = JSON.stringify(puntos);
    const c = this.curvas[nombre];
    if (c?.clave === clave) return c;
    const gl = this.gl, m = muestrearCurva(puntos), px = new Uint8Array(m.length * 4);
    m.forEach((y, i) => px.fill(Math.round(y * 255), i * 4, i * 4 + 4));
    const tex = c?.tex || gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    parametrosTextura(gl);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, m.length, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, px);
    return (this.curvas[nombre] = { tex, clave, w: m.length, h: 1 });
  }

  // valores: { NOMBRE: valor }; imagenes: { NOMBRE: { tex, w, h } } para entradas image/audio.
  // Devuelve la textura final (origen abajo a la izquierda, como en ISF).
  dibujar(ancho, alto, valores, imagenes = {}) {
    const gl = this.gl;
    const ahora = performance.now();
    const TIME = (ahora - this.tInicio) / 1000, TIMEDELTA = (ahora - this.tAnterior) / 1000;
    this.tAnterior = ahora;
    const d = new Date();
    const vars = { WIDTH: ancho, HEIGHT: alto };
    for (const [k, v] of Object.entries(valores)) if (typeof v === 'number') vars[k] = v;
    const generados = this.generadores.paso(TIMEDELTA, valores);
    this.actual = this.programaPara(definesDe(this.isf, valores));
    this.salida = this.asegurarObjetivo(this.salida, ancho, alto, !this.isf.ajustes.limitar);

    gl.useProgram(this.actual.programa);
    gl.bindVertexArray(this.vao);
    gl.disable(gl.BLEND);
    this.isf.pases.forEach((pase, indice) => {
      const w = Math.max(1, Math.round(pase.WIDTH !== undefined ? evaluarTamano(pase.WIDTH, vars) : ancho));
      const h = Math.max(1, Math.round(pase.HEIGHT !== undefined ? evaluarTamano(pase.HEIGHT, vars) : alto));
      let destino;
      if (pase.TARGET) {
        this.objetivos[pase.TARGET] = this.asegurarObjetivo(this.objetivos[pase.TARGET], w, h, !!pase.FLOAT);
        destino = this.objetivos[pase.TARGET].escritura;
      } else {
        this.salida = this.asegurarObjetivo(this.salida, w, h, !this.isf.ajustes.limitar);
        destino = this.salida.escritura;
      }
      gl.bindFramebuffer(gl.FRAMEBUFFER, destino.fbo);
      gl.viewport(0, 0, w, h);
      gl.uniform1i(this.u('PASSINDEX'), indice);
      gl.uniform2f(this.u('RENDERSIZE'), w, h);
      gl.uniform1f(this.u('TIME'), TIME);
      gl.uniform1f(this.u('CLOCK_TIME'), TIME);
      gl.uniform1f(this.u('TIMEDELTA'), TIMEDELTA);
      gl.uniform4f(this.u('DATE'), d.getFullYear(), d.getMonth() + 1, d.getDate(), d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds() + d.getMilliseconds() / 1000);
      gl.uniform1i(this.u('FRAMEINDEX'), this.cuadro);
      for (const [n, v] of Object.entries(generados)) gl.uniform1f(this.u(n), v);

      let unidad = 0;
      const ligar = (nombre, t) => {
        gl.activeTexture(gl.TEXTURE0 + unidad);
        gl.bindTexture(gl.TEXTURE_2D, t?.tex || this.vacia);
        gl.uniform1i(this.u(nombre), unidad++);
        gl.uniform2f(this.u(`_${nombre}_imgSize`), t?.w || 1, t?.h || 1);
        gl.uniform4f(this.u(`_${nombre}_imgRect`), 0, 0, 1, 1);
        gl.uniform1i(this.u(`_${nombre}_flip`), 0);
      };
      for (const e of this.isf.entradas) {
        const v = valores[e.NAME];
        if (e.tipo === 'curve') { ligar(e.NAME, this.curva(e.NAME, v ?? e.DEFAULT)); continue; }
        if (TIPOS_IMAGEN.has(e.tipo)) { ligar(e.NAME, imagenes[e.NAME]); continue; }
        const loc = this.u(e.NAME);
        if (e.tipo === 'float') gl.uniform1f(loc, +v || 0);
        else if (e.tipo === 'bool' || e.tipo === 'event') gl.uniform1i(loc, v ? 1 : 0);
        else if (e.tipo === 'long' || e.tipo === 'int') gl.uniform1i(loc, Math.round(+v || 0));
        else if (e.tipo === 'color') gl.uniform4fv(loc, v || [1, 1, 1, 1]);
        else if (e.tipo === 'point2d' || e.tipo === 'floatrange') gl.uniform2fv(loc, v || [0, 0]);
      }
      for (const i of this.isf.importados) ligar(i.NAME, this.importados[i.NAME]);
      for (const [nombre, obj] of Object.entries(this.objetivos)) ligar(nombre, { tex: obj.lectura.tex, w: obj.w, h: obj.h });
      // mm_LastFrame de MadMapper: el cuadro anterior de este mismo Material.
      if (this.isf.tipo !== 'isf') ligar('mm_LastFrame', { tex: this.salida.lectura.tex, w: this.salida.w, h: this.salida.h });

      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      // Doble buffer: el pase siguiente (y el cuadro siguiente) leen lo recién dibujado.
      const obj = pase.TARGET ? this.objetivos[pase.TARGET] : this.salida;
      [obj.lectura, obj.escritura] = [obj.escritura, obj.lectura];
    });
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.activeTexture(gl.TEXTURE0);
    this.cuadro++;
    return this.salida.lectura.tex;
  }

  destruir() {
    const gl = this.gl;
    for (const obj of [this.salida, ...Object.values(this.objetivos)]) {
      if (obj) for (const b of [obj.lectura, obj.escritura]) { gl.deleteTexture(b.tex); gl.deleteFramebuffer(b.fbo); }
    }
    for (const i of [...Object.values(this.importados), ...Object.values(this.curvas)]) gl.deleteTexture(i.tex);
    gl.deleteTexture(this.vacia);
    for (const p of this.programas.values()) gl.deleteProgram(p.programa);
    gl.deleteVertexArray(this.vao);
  }
}

function cuadroCompleto(gl) {
  const vao = gl.createVertexArray();
  gl.bindVertexArray(vao);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  return vao;
}

function parametrosTextura(gl) {
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
}

function crearBuffer(gl, w, h, flotante) {
  const tex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, tex);
  parametrosTextura(gl);
  if (flotante) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.HALF_FLOAT, null);
  else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  const fbo = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
  gl.clearColor(0, 0, 0, 0);
  gl.clear(gl.COLOR_BUFFER_BIT);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  return { tex, fbo };
}

// ISF espera el origen de las imágenes abajo a la izquierda: se suben volteadas.
// imp: la entrada de IMPORTED, por si trae GL_TEXTURE_MIN_FILTER / MAG_FILTER / WRAP (MadMapper).
export function texturaDeImagen(gl, fuente, tex = gl.createTexture(), imp = null) {
  gl.bindTexture(gl.TEXTURE_2D, tex);
  parametrosTextura(gl);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, fuente);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  const filtro = (k) => gl[String(imp?.[k] || '').toUpperCase()];
  const min = filtro('GL_TEXTURE_MIN_FILTER'), mag = filtro('GL_TEXTURE_MAG_FILTER'), wrap = filtro('GL_TEXTURE_WRAP');
  if (min) {
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, min);
    if (min !== gl.LINEAR && min !== gl.NEAREST) gl.generateMipmap(gl.TEXTURE_2D);
  }
  if (mag) gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, mag);
  if (wrap) for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, wrap);
  return tex;
}

function texturaVacia(gl) {
  const t = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 0]));
  return t;
}
