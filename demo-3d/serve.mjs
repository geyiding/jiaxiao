import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { extname, resolve, sep } from 'node:path';

const root = fileURLToPath(new URL('.', import.meta.url));
const assets = resolve(root, '../assets');
const types = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript',
  '.mjs': 'text/javascript', '.png': 'image/png', '.wav': 'audio/wav' };
const server = createServer(async (req, res) => {
  try {
    const path = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
    const isAsset = path.startsWith('/assets/');
    const base = isAsset ? assets : root;
    const file = resolve(base, path === '/' ? 'index.html' : path.slice(isAsset ? 8 : 1));
    const ext = extname(file);
    if (!file.startsWith(resolve(base) + sep) || !types[ext] ||
        (isAsset && !['.png', '.wav'].includes(ext))) throw new Error();
    const data = await readFile(file);
    res.writeHead(200, { 'Content-Type': types[ext], 'Cache-Control': 'no-cache' });
    res.end(data);
  } catch {
    res.writeHead(404).end();
  }
});
server.listen(Number(process.env.PORT ?? 4173), '127.0.0.1', () => {
  console.log(`http://127.0.0.1:${server.address().port}/`);
});
