// Minimal static server for the browser tests (AudioWorklet and canvas pixel access need http, not file://).
const http = require('http'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.webp': 'image/webp', '.json': 'application/json', '.png': 'image/png', '.md': 'text/markdown' };
module.exports = () => new Promise(res => {
  const srv = http.createServer((req, rsp) => {
    const rel = decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html';
    const file = path.join(root, path.normalize(rel));
    if (!file.startsWith(root)) { rsp.writeHead(403); return rsp.end(); }
    fs.readFile(file, (err, data) => {
      if (err) { rsp.writeHead(404); return rsp.end('not found'); }
      rsp.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' }); rsp.end(data);
    });
  });
  srv.listen(0, '127.0.0.1', () => res({ url: `http://127.0.0.1:${srv.address().port}/index.html`, close: () => srv.close() }));
});
