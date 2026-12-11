// Sirve el prototipo en la red local para abrirlo desde el iPad. Uso: node servidor.mjs
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { networkInterfaces } from 'node:os';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = fileURLToPath(new URL('.', import.meta.url));
const PUERTO = Number(process.env.PORT) || 8090;
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.fs': 'text/plain; charset=utf-8', '.glsl': 'text/plain; charset=utf-8' };
const PUBLICOS = new Set(['/index.html', '/app.js', '/geometria.js', '/isf.js', '/generadores.js', '/reparar.js']);
const SHADER = /^\/shaders\/(madmapper\/)?[\w-]+\.(fs|glsl)$/;

createServer(async (req, res) => {
  const ruta = normalize(decodeURIComponent(new URL(req.url, 'http://x').pathname)).replace(/\\/g, '/');
  const archivo = ruta === '/' ? '/index.html' : ruta;
  if (!PUBLICOS.has(archivo) && !SHADER.test(archivo)) { res.writeHead(404).end('No existe'); return; }
  try {
    const datos = await readFile(join(RAIZ, archivo));
    res.writeHead(200, { 'Content-Type': TIPOS[extname(archivo)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    res.end(datos);
  } catch {
    res.writeHead(404).end('No existe');
  }
}).listen(PUERTO, '0.0.0.0', () => {
  console.log(`Mapiko prototipo en http://localhost:${PUERTO}`);
  for (const lista of Object.values(networkInterfaces())) {
    for (const r of lista) if (r.family === 'IPv4' && !r.internal) console.log(`  desde el iPad (misma Wi-Fi): http://${r.address}:${PUERTO}`);
  }
});
