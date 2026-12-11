// Pruebas del cargador ISF (sin GPU). Correr con: node --test pruebas-isf.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import {
  parsearISF, valoresPorDefecto, traducirISF, traducirMacros, evaluarTamano, explicarError,
  jsonTolerante, definesDe, muestrearCurva, FX_MEDIO,
} from './isf.js';
import { Generadores } from './generadores.js';
import { flotarLiterales, envolverEnteros, nombresEnteros, izarGlobal, flotarMacros, erroresDelLog } from './reparar.js';

const dir = new URL('./shaders/', import.meta.url);
const incluidos = readdirSync(dir).filter((f) => f.endsWith('.fs'));

test('los shaders incluidos se analizan y traducen sin restos de GLSL de escritorio', () => {
  assert.ok(incluidos.length >= 4);
  for (const f of incluidos) {
    const isf = parsearISF(readFileSync(new URL(f, dir), 'utf8'));
    const { frag, vert } = traducirISF(isf);
    assert.match(frag, /^#version 300 es/);
    assert.doesNotMatch(frag, /gl_FragColor|texture2D|IMG_(NORM_|THIS_)?PIXEL|IMG_SIZE/, f);
    assert.match(vert, /isf_vertShaderInit\(\);/);
  }
});

test('el encabezado da entradas, pases y valores por defecto', () => {
  const isf = parsearISF(readFileSync(new URL('rayas.fs', dir), 'utf8'));
  assert.deepEqual(isf.entradas.map((e) => e.tipo), ['float', 'float', 'float', 'bool', 'long', 'event']);
  assert.deepEqual(valoresPorDefecto(isf.entradas), { ancho: 0.1, angulo: 0, velocidad: 0.2, invertir: false, modo: 0, destello: false });
  const eco = parsearISF(readFileSync(new URL('eco.fs', dir), 'utf8'));
  assert.equal(eco.pases.length, 2);
  assert.equal(eco.pases[0].TARGET, 'memoria');
  assert.match(traducirISF(eco).frag, /uniform sampler2D memoria;/);
});

test('los macros de imagen se traducen, también anidados', () => {
  assert.equal(traducirMacros('IMG_NORM_PIXEL(a, vec2(0.5))'), 'texture(a, vec2(0.5))');
  assert.equal(traducirMacros('IMG_PIXEL(a, gl_FragCoord.xy)'), 'texture(a, (gl_FragCoord.xy) / _a_imgSize)');
  assert.equal(traducirMacros('IMG_THIS_PIXEL(b)'), 'texture(b, isf_FragNormCoord)');
  assert.equal(
    traducirMacros('IMG_PIXEL(a, IMG_SIZE(a) * 0.5)'),
    'texture(a, (_a_imgSize * 0.5) / _a_imgSize)',
  );
});

test('acepta IMPORTED como objeto o como lista, y JSON con comas sobrantes', () => {
  const a = parsearISF('/*{ "IMPORTED": { "tex": { "PATH": "a.png" } }, }*/ void main(){}');
  const b = parsearISF('/*{ "IMPORTED": [ { "NAME": "tex", "PATH": "a.png" } ] }*/ void main(){}');
  assert.deepEqual(a.importados, [{ NAME: 'tex', PATH: 'a.png' }]);
  assert.deepEqual(b.importados, [{ NAME: 'tex', PATH: 'a.png' }]);
  assert.match(traducirISF(a).frag, /uniform sampler2D tex;/);
});

test('rechaza archivos que no son ISF con un mensaje claro', () => {
  assert.throws(() => parsearISF('void main(){}'), /encabezado JSON/);
  assert.throws(() => parsearISF('/*{ "INPUTS": [ { "NAME": "x", "TYPE": "rara" } ] }*/'), /Tipo de entrada desconocido/);
});

test('los tamaños de pase se evalúan sin ejecutar código arbitrario', () => {
  assert.equal(evaluarTamano('$WIDTH/2.0', { WIDTH: 1920 }), 960);
  assert.equal(evaluarTamano('floor($HEIGHT*0.33)', { HEIGHT: 1080 }), 356);
  assert.equal(evaluarTamano(64, {}), 64);
  assert.throws(() => evaluarTamano('alert(1)', {}), /no permitida/);
  assert.throws(() => evaluarTamano('$NADA', {}), /desconocida/);
});

test('los errores del compilador apuntan al archivo y la línea originales', () => {
  assert.equal(explicarError('ERROR: 0:20: x undeclared'), 'línea 20: x undeclared');
  assert.equal(explicarError('ERROR: 1:7: y undeclared', ['el .fs', 'MadNoise.glsl']), 'MadNoise.glsl, línea 7: y undeclared');
});

// ---------- Materials de MadMapper ----------

// Un Material escrito como los de MadMapper: sin main, claves en minúsculas, comas de más y de menos.
const MATERIAL = `/*{
    "RESOURCE_TYPE": "Material For MadMapper",
    "INPUTS": [
        { "Label": "Animación/Velocidad", "NAME": "mat_speed", "TYPE": "float", "MIN": 0.0, "MAX": 2., "DEFAULT": .5 },
        { "LABEL": "Pasos", "NAME": "mat_pasos", "TYPE": "int", "MIN": 1, "MAX": 5, "DEFAULT": 2 },
        { "LABEL": "Forma", "NAME": "mat_forma", "TYPE": "long", "DEFAULT": "Círculo", "VALUES": ["Nada", "Círculo", "Cuadro dos"], "FLAGS": "generate_as_define" },
        { "LABEL": "Aleatorio", "NAME": "ALEATORIO", "TYPE": "bool", "DEFAULT": "True", "FLAGS": "generate_as_define,button" },
        { "LABEL": "Más uno", "NAME": "mat_mas", "TYPE": "bool", "FLAGS": "button,trigger" },
        { "LABEL": "Rango", "NAME": "mat_rango", "TYPE": "floatRange", "DEFAULT": [0.2, 0.8] },
        { "LABEL": "Curva", "NAME": "mat_curva", "TYPE": "curve", "DEFAULT": [0,0, 1,1,] },
        { "LABEL": "Centro", "NAME": "mat_centro", "TYPE": "point2D", "DEFAULT": 0.5 },
        { "LABEL": "Oculto", "NAME": "mat_oculto", "TYPE": "float", "FLAGS": "hidden" },
    ],
    // los generadores corren en el CPU
    "GENERATORS": [
        {"NAME": "mat_tiempo", "TYPE": "time_base", "PARAMS": {"speed": "mat_speed", "speed_curve": 2}}
        {"NAME": "mat_cuenta", "TYPE": "incrementer", "PARAMS": {"increment": "mat_mas"}},
    ],
    "RENDER_SETTINGS": { "CLAMP_MATERIAL_OUTPUT": false },
}*/

#include "Comun.glsl"

vec4 materialColorForPixel( vec2 texCoord )
{
    return vec4(doble(texCoord.x) * mat_tiempo, IMG_NORM_PIXEL(mat_curva, vec2(texCoord.x, 0.5)).r, mat_cuenta, 1.0);
}
`;

test('lee el encabezado de un Material de MadMapper', () => {
  const m = parsearISF(MATERIAL);
  assert.equal(m.tipo, 'material');
  const por = Object.fromEntries(m.entradas.map((e) => [e.NAME, e]));
  assert.equal(por.mat_speed.LABEL, 'Animación › Velocidad');
  assert.equal(por.mat_speed.DEFAULT, 0.5);
  assert.deepEqual(por.mat_forma.LABELS, ['Nada', 'Círculo', 'Cuadro dos']);
  assert.deepEqual(por.mat_forma.VALUES, [0, 1, 2]);
  assert.equal(por.mat_forma.DEFAULT, 1);
  assert.equal(por.ALEATORIO.DEFAULT, true);
  assert.equal(por.mat_mas.tipo, 'event');
  assert.deepEqual(por.mat_centro.DEFAULT, [0.5, 0.5]);
  assert.ok(por.mat_oculto.oculta);
  assert.deepEqual(m.generadores.map((g) => [g.NAME, g.TYPE]), [['mat_tiempo', 'time_base'], ['mat_cuenta', 'incrementer']]);
  assert.equal(m.ajustes.limitar, false);
  assert.deepEqual(valoresPorDefecto(m.entradas).mat_rango, [0.2, 0.8]);
});

test('jsonTolerante acepta lo que escriben los archivos reales', () => {
  assert.deepEqual(jsonTolerante('{ "a": 360., "b": .5, "c": -1.0f, "d": True, // nota\n "e": [1,2,], }'), { a: 360, b: 0.5, c: -1, d: true, e: [1, 2] });
  assert.deepEqual(jsonTolerante('{ "l": [ {"x": 1} {"x": 2} ], "t": "dos\nlíneas" }'), { l: [{ x: 1 }, { x: 2 }], t: 'dos\nlíneas' });
  assert.deepEqual(jsonTolerante('{ "url": "http://a/b", "v": "/custom/BPM/bpm" }'), { url: 'http://a/b', v: '/custom/BPM/bpm' });
});

test('un Material se traduce con main, includes, defines y uniforms de generadores', () => {
  const m = parsearISF(MATERIAL);
  const defines = definesDe(m, valoresPorDefecto(m.entradas));
  assert.equal(defines, '#define mat_forma_IS_Círculo\n#define ALEATORIO_IS_true'.replace('Círculo', 'C_rculo'));
  assert.match(definesDe(m, { mat_forma: 2, ALEATORIO: false }), /mat_forma_IS_Cuadro_dos[\s\S]*ALEATORIO_IS_false/);
  const { frag, archivosFrag } = traducirISF(m, { incluidos: { 'comun.GLSL': 'float doble(float x) { return x * 2.0; }' }, defines, lineaInicial: 22 });
  assert.match(frag, /uniform float mat_tiempo;/);
  assert.match(frag, /uniform int mat_pasos;/);
  assert.match(frag, /uniform vec2 mat_rango;/);
  assert.match(frag, /uniform sampler2D mat_curva;/);
  assert.match(frag, /uniform sampler2D mm_LastFrame;/);
  assert.match(frag, /#line 22 0\n/);
  assert.match(frag, /#line 1 1\nfloat doble/);
  assert.match(frag, /materialColorForPixel\(isf_FragNormCoord\); isf_FragColor = c;/);
  assert.doesNotMatch(frag, /#include|IMG_NORM_PIXEL/);
  assert.equal(archivosFrag[1], 'Comun.glsl');
  assert.throws(() => traducirISF(m, {}), /Falta el archivo incluido Comun\.glsl/);
});

test('un Surface FX recibe el medio como entrada y FX_NORM_PIXEL lo lee', () => {
  const fx = parsearISF('/*{ "INPUTS": [ { "NAME": "fx_k", "TYPE": "float" } ] }*/\nvec4 fxColorForPixel(vec2 mm_FragNormCoord) { return FX_NORM_PIXEL(mm_FragNormCoord) * fx_k; }');
  assert.equal(fx.tipo, 'fx');
  assert.equal(fx.entradas[0].NAME, FX_MEDIO);
  const { frag } = traducirISF(fx);
  assert.match(frag, new RegExp(`texture\\(${FX_MEDIO}, mm_FragNormCoord\\)`));
  assert.match(frag, /fxColorForPixel\(isf_FragNormCoord\)/);
});

test('un Material de láser o una textura cúbica se rechazan con un mensaje claro', () => {
  assert.throws(() => parsearISF('/*{ "RESOURCE_TYPE": "Laser Material for MadMapper" }*/ void laserMaterialFunc(int a){}'), /láser/);
  assert.throws(() => parsearISF('/*{ "IMPORTED": [ { "NAME": "c", "TYPE": "cube", "PATH": "x" } ] }*/ vec4 materialColorForPixel(vec2 t){return vec4(1);}'), /cúbicas/);
});

test('la curva se muestrea entre sus puntos', () => {
  const c = muestrearCurva([0, 0, 1, 1], 5);
  assert.deepEqual([...c].map((x) => +x.toFixed(3)), [0, 0.25, 0.5, 0.75, 1]);
  assert.equal(muestrearCurva([0.5, 0.3], 3)[0], Math.fround(0.3));
});

// ---------- Generadores ----------

test('time_base suma velocidad por tiempo, con curva, reversa, BPM y reset', () => {
  const g = new Generadores([{ NAME: 't', TYPE: 'time_base', PARAMS: { speed: 'v', speed_curve: 2, reverse: 'r', reset: 'z' } }]);
  g.paso(0.1, { v: -2, r: false, z: false });
  assert.equal(+g.valores.t.toFixed(6), -0.4); // -(2^2) * 0.1, conserva el signo
  g.paso(0.1, { v: 1, r: true, z: false });
  assert.equal(+g.valores.t.toFixed(6), -0.5);
  g.paso(0.1, { v: 1, r: false, z: true });
  assert.equal(+g.valores.t.toFixed(6), 0.1);
  const b = new Generadores([{ NAME: 't', TYPE: 'time_base', PARAMS: { speed: 0.3, bpm_sync: true } }]);
  b.paso(0.1, {});
  assert.equal(+b.valores.t.toFixed(6), 0.05); // 0.3 se cuantiza a 1/4 de pulso, a 120 BPM: 0.25*2*0.1
});

test('time_base con strob solo avanza cada tantos segundos', () => {
  const g = new Generadores([{ NAME: 't', TYPE: 'time_base', PARAMS: { speed: 1, strob: 0.25 } }]);
  const vals = [];
  for (let i = 0; i < 6; i++) vals.push(+g.paso(0.1, {}).t.toFixed(6));
  assert.deepEqual(vals, [0.1, 0.1, 0.3, 0.3, 0.5, 0.5]);
});

test('animator, shaper, multiplier, incrementer, linear_filter, adsr y pass_thru', () => {
  const e = [{ NAME: 'forma', tipo: 'long', LABELS: ['Smooth', 'Cut'], VALUES: [0, 1] }];
  const g = new Generadores([
    { NAME: 'a', TYPE: 'animator', PARAMS: { speed: 1, shape: 'In' } },
    { NAME: 's', TYPE: 'shaper', PARAMS: { input_value: 0.75, shape: 'forma' } },
    { NAME: 'm', TYPE: 'multiplier', PARAMS: { value1: 'x', value2: 3 } },
    { NAME: 'i', TYPE: 'incrementer', PARAMS: { increment: 'mas', decrement: 'menos' } },
    { NAME: 'l', TYPE: 'linear_filter', PARAMS: { input_value: 'x', duration: 1 } },
    { NAME: 'r', TYPE: 'adsr', PARAMS: { input_value: 'x', attack: 0, release: 0, decay: 0.15 } },
    { NAME: 'p', TYPE: 'pass_thru', PARAMS: { input_value: '/custom/BPM/bpm' } },
  ], e);
  let v = g.paso(0.25, { forma: 1, x: 2, mas: true, menos: false });
  assert.equal(v.a, 0.25);
  assert.equal(v.s, 1); // Cut en 0.75
  assert.equal(v.m, 6);
  assert.equal(v.i, 1);
  assert.equal(v.l, 2);
  assert.equal(v.p, 120);
  v = g.paso(0.25, { forma: 0, x: 0, mas: true, menos: false }); // el botón sigue apretado: no cuenta otra vez
  assert.equal(v.i, 1);
  assert.equal(v.l, 1.5); // va de 2 a 0 en 1 s: a los 0.25 s lleva un cuarto
  assert.equal(v.r, 0); // ya pasó el decay de 0.15 s y release 0 baja de golpe
  v = g.paso(0.25, { forma: 0, x: 0, mas: false, menos: true });
  assert.equal(v.i, 0);
});

// ---------- Reparaciones de GLSL de escritorio a GLSL ES (solo prototipo) ----------

test('los enteros pasan a float donde va un float, no en índices, bits ni declaraciones de int', () => {
  assert.equal(flotarLiterales('  float sum = 0;'), '  float sum = 0.0;');
  assert.equal(flotarLiterales('    int n = int(texCoord.y * 8);'), '    int n = int(texCoord.y * 8.0);');
  assert.equal(flotarLiterales('  for (int i = 0; i < 16; i++) { x += a[i+1] * 2; }'), '  for (int i = 0; i < 16; i++) { x += a[i+1] * 2.0; }');
  assert.equal(flotarLiterales('  float k = step(0+I, 1.-uv.y) * float(n % 3) + 2e3 + 0x1F;'), '  float k = step(0.0+I, 1.-uv.y) * float(n % 3) + 2e3 + 0x1F;');
  assert.equal(flotarLiterales('#define N 4'), '#define N 4');
  assert.equal(flotarLiterales('  x = 2; // 3 ovejas'), '  x = 2.0; // 3 ovejas');
});

test('las variables enteras se envuelven en float() salvo donde se asignan o se incrementan', () => {
  const e = new Set(['i']);
  assert.equal(envolverEnteros('  vec3 v = vec3(i * 0.2, t, i++);', e), '  vec3 v = vec3(float(i) * 0.2, t, i++);');
  assert.equal(envolverEnteros('  i = i + 1;', e), '  i = float(i) + 1;');
  assert.deepEqual([...nombresEnteros(['uniform int a;\nconst highp int b = 2;\nfloat f(int c) {}'])], ['a', 'b', 'c']);
});

test('una global con valor no constante se declara sola y se asigna al inicio de main', () => {
  const r = izarGlobal(['', 'float t = base - desfase; // nota', 'x'], 1);
  assert.deepEqual(r.lineas, ['', 'float t; // nota', 'x']);
  assert.equal(r.asignacion, 't = base - desfase;');
  const m = parsearISF(MATERIAL);
  const { frag } = traducirISF(m, { incluidos: { 'Comun.glsl': '' }, globales: { fragmento: ['t = 1.0;'] } });
  assert.match(frag, /void _mapiko_globales\(\) \{ t = 1\.0; \}\nvoid main\(\) \{ _mapiko_globales\(\);/);
});

test('el error en una línea puede venir de una macro y se repara la macro', () => {
  const r = flotarMacros('vec2 uv = x * INV;', { lib: '#ifndef INV\n  #define INV 1.0 / 256\n#endif', otra: '#define NADA 3' });
  assert.deepEqual(r, { lib: '#ifndef INV\n  #define INV 1.0 / 256.0\n#endif' });
  assert.deepEqual(erroresDelLog("ERROR: 2:204: '/' : wrong operand types\nERROR: 0:7: 'x' : undeclared"), [
    { fuente: 2, linea: 204, msg: "'/' : wrong operand types" },
    { fuente: 0, linea: 7, msg: "'x' : undeclared" },
  ]);
});

test('el encabezado puede venir después de otros comentarios y la línea del GLSL es la del archivo', () => {
  const m = parsearISF('// autor\n/* otro comentario */\n/*{ "INPUTS": [] }*/\nvec4 materialColorForPixel(vec2 t) { return vec4(1.0); }');
  assert.equal(m.tipo, 'material');
  assert.equal(m.lineaGLSL, 3);
  assert.match(traducirISF(m).frag, /#line 3 0\n/);
});
