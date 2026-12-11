// Reparaciones para que el GLSL de escritorio (1.50, el de MadMapper) compile como GLSL ES 3.00 en WebGL.
// El GLSL de escritorio convierte int a float solo; GLSL ES no. Solo se tocan las líneas que el compilador
// rechaza, guiadas por su mensaje, y se prueba una reparación a la vez.
// Solo es para el prototipo: en la app nativa glslang acepta el dialecto de escritorio tal cual.

export function erroresDelLog(log) {
  const out = [];
  for (const m of String(log).matchAll(/ERROR:\s*(\d+):(\d+):\s*([^\n]*)/g)) out.push({ fuente: +m[1], linea: +m[2], msg: m[3] });
  return out;
}

const TIPO_ENTERO = /\b(?:(?:const|uniform|in|out|flat)\s+)*(?:(?:highp|mediump|lowp)\s+)?(?:int|uint)\s+(\w+)/g;
export function nombresEnteros(textos) {
  const s = new Set();
  for (const t of textos) for (const m of String(t || '').matchAll(TIPO_ENTERO)) s.add(m[1]);
  return s;
}

// Recorre una línea y llama a `cambiar(token, previo)` con cada número entero o identificador que no esté
// en un lugar donde el entero hace falta: índices [..], texelFetch(..), bits (% << >> & | ^), case, o
// declaraciones de enteros.
// Cuenta lo de más adentro: en "int n = int(x * 8);" el 8 está dentro de int(...) y sí va como float.
function recorrer(linea, cambiar) {
  if (/^\s*#/.test(linea)) return linea;
  const base = /^\s*(?:(?:const|highp|mediump|lowp)\s+)*(?:int|uint|ivec\d|uvec\d)\s+\w+/.test(linea) || /^\s*case\b/.test(linea) ? 'e' : 'n';
  const pila = [];
  let out = '', i = 0;
  const enEntero = () => (pila.length ? pila[pila.length - 1] : base) === 'e';
  while (i < linea.length) {
    const c = linea[i];
    if (c === '/' && linea[i + 1] === '/') { out += linea.slice(i); break; }
    if (c === '[') { pila.push('e'); out += c; i++; continue; }
    if (c === ']') { pila.pop(); out += c; i++; continue; }
    if (c === '(') {
      const antes = out.match(/(\w+)\s*$/)?.[1];
      pila.push(antes === 'texelFetch' || (antes === 'for' && /^\(\s*(int|uint)\b/.test(linea.slice(i))) ? 'e' : 'n');
      out += c; i++; continue;
    }
    if (c === ')') { pila.pop(); out += c; i++; continue; }
    const m = linea.slice(i).match(/^(?:\d+\.\d*(?:[eE][-+]?\d+)?|\.\d+(?:[eE][-+]?\d+)?|\d+[eE][-+]?\d+|0[xX][0-9a-fA-F]+[uU]?|\d+[uU]?|[A-Za-z_]\w*)/);
    if (m) {
      const tok = m[0];
      const resto = linea.slice(i + tok.length);
      const bits = /[%&|^]|<<|>>/.test(out.trimEnd().slice(-2) + resto.trimStart().slice(0, 2));
      out += enEntero() || bits ? tok : cambiar(tok, out, resto);
      i += tok.length;
      continue;
    }
    out += c;
    i++;
  }
  return out;
}

// 3 -> 3.0 donde va un float.
export function flotarLiterales(linea) {
  return recorrer(linea, (tok, antes) => (/^\d+$/.test(tok) && !/[\w.]$/.test(antes) ? tok + '.0' : tok));
}

// El error puede estar en una macro que se usa en la línea: "#define K 1.0 / 256" -> "#define K 1.0 / 256.0".
// Devuelve las fuentes cambiadas como { clave: texto }.
export function flotarMacros(linea, fuentes) {
  const usados = new Set(linea.match(/[A-Za-z_]\w*/g) || []);
  const cambios = {};
  for (const [clave, texto] of Object.entries(fuentes)) {
    if (!texto) continue;
    const nuevo = texto.replace(/^(\s*#\s*define\s+(\w+)\s+)(.+)$/gm, (todo, cab, nombre, cuerpo) =>
      (usados.has(nombre) && /\d/.test(cuerpo) ?cab + flotarLiterales(cuerpo) : todo));
    if (nuevo !== texto) cambios[clave] = nuevo;
  }
  return cambios;
}

// i -> float(i) para variables enteras que se mezclan con float.
export function envolverEnteros(linea, enteros) {
  return recorrer(linea, (tok, antes, resto) => {
    if (!enteros.has(tok) || /\.\s*$/.test(antes) || /^\s*(\(|\[|\+\+|--|=(?!=)|[-+*/]=)/.test(resto) || /(\+\+|--)\s*$/.test(antes)) return tok;
    return `float(${tok})`;
  });
}

// "float t = uniforme * 2.0;" fuera de una función: GLSL ES exige constantes. Se deja la declaración
// y la asignación pasa a una función que corre al inicio de main(). Devuelve null si no lo reconoce.
export function izarGlobal(lineas, i) {
  let fin = i, texto = lineas[i];
  while (!texto.includes(';') && fin + 1 < lineas.length && fin - i < 20) texto += '\n' + lineas[++fin];
  const m = texto.match(/^(\s*)(?:const\s+)?((?:(?:highp|mediump|lowp)\s+)?\w+)\s+(\w+)\s*=\s*([^;]*);([\s\S]*)$/);
  if (!m) return null;
  const [, sangria, tipo, nombre, valor, resto] = m;
  const nuevas = [...lineas];
  nuevas[i] = `${sangria}${tipo} ${nombre};${resto.split('\n')[0]}`;
  for (let k = i + 1; k <= fin; k++) nuevas[k] = '';
  return { lineas: nuevas, asignacion: `${nombre} = ${valor.replace(/\s*\n\s*/g, ' ')};` };
}
