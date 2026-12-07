// Penggerak profiling web: menyajikan build/web, menjalankan skenario yang
// sudah ada di harness, lalu menyimpan JSON, screenshot UI, dan frame chart.
//
// Pemakaian (dari folder campus_notify):
//   node tool/perf/run_web.mjs baseline 8088
//
// Butuh `playwright-core` dan Chrome terpasang. Skrip ini tidak dipakai
// aplikasi produksi.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

// `createRequire` menghormati NODE_PATH, sehingga playwright-core boleh
// dipasang di luar repo (tidak menambah node_modules ke repository).
const require = createRequire(import.meta.url);
const { chromium } = require('playwright-core');

const label = process.argv[2] ?? 'run';
const port = Number(process.argv[3] ?? 8088);
const root = path.resolve('build/web');
const outDir = path.resolve('build/perf');
fs.mkdirSync(outDir, { recursive: true });

const mime = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript',
  '.mjs': 'text/javascript',
  '.json': 'application/json',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.css': 'text/css',
  '.ico': 'image/x-icon',
  '.map': 'application/json',
};

const server = http.createServer((req, res) => {
  const url = decodeURIComponent((req.url ?? '/').split('?')[0]);
  let file = path.join(root, url === '/' ? 'index.html' : url);
  if (!file.startsWith(root)) {
    res.writeHead(403).end();
    return;
  }
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    file = path.join(root, 'index.html');
  }
  res.writeHead(200, {
    'content-type': mime[path.extname(file)] ?? 'application/octet-stream',
    'cache-control': 'no-store',
  });
  fs.createReadStream(file).pipe(res);
});

await new Promise((resolve) => server.listen(port, '127.0.0.1', resolve));

const browser = await chromium.launch({ channel: 'chrome', headless: true });
const page = await browser.newPage({
  viewport: { width: 1280, height: 800 },
  deviceScaleFactor: 1,
});

let report = null;
page.on('console', async (message) => {
  const text = message.text();
  if (text.startsWith('PERF_JSON:')) {
    report = JSON.parse(text.slice('PERF_JSON:'.length));
  }
  if (text.includes('PERF_LIST_READY')) {
    await page.waitForTimeout(350);
    await page.screenshot({ path: path.join(outDir, `${label}-notes-web.png`) });
  }
  if (text.startsWith('===') || text.startsWith('PERF')) {
    console.log(text);
  }
});

await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'load' });

const deadline = Date.now() + 180_000;
while (!report && Date.now() < deadline) {
  await page.waitForTimeout(500);
}
await browser.close();
server.close();

if (!report) {
  console.error('Tidak menerima PERF_JSON dari aplikasi.');
  process.exit(1);
}

fs.writeFileSync(
  path.join(outDir, `${label}.json`),
  JSON.stringify(report, null, 2),
);

// Render frame chart dari JSON yang baru direkam.
const chartBrowser = await chromium.launch({ channel: 'chrome', headless: true });
const chartPage = await chartBrowser.newPage({
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: 1,
});
chartPage.on('pageerror', (error) => console.error('chart error:', error));
chartPage.on('console', (message) => {
  if (message.type() === 'error') console.error('chart console:', message.text());
});
await chartPage.setContent(chartHtml(report), { waitUntil: 'load' });
await chartPage.waitForTimeout(300);
await chartPage.screenshot({
  path: path.join(outDir, `${label}-frame-chart.png`),
});
await chartBrowser.close();

console.log(`Tersimpan: ${path.join(outDir, `${label}.json`)}`);

function chartHtml(data) {
  const frames = data.frames ?? [];
  const maxMs = Math.max(16.67, ...frames.map((f) => f.totalMs));
  const height = 720;
  const width = 1280;
  return `<!doctype html><html><body style="margin:0;background:#101418">
  <canvas id="c" width="${width}" height="${height}"></canvas>
  <script>
    const frames = ${JSON.stringify(frames)};
    const maxMs = ${maxMs};
    const c = document.getElementById('c');
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#101418';
    ctx.fillRect(0, 0, ${width}, ${height});
    const padL = 56, padR = 40, padT = 132, padB = 72;
    const chartW = (${width} - padR) - padL, chartH = (${height} - padB) - padT;
    const y = (ms) => (${height} - padB) - (ms / (maxMs * 1.08)) * chartH;

    ctx.strokeStyle = '#263038';
    ctx.lineWidth = 1;
    for (let ms = 16.67; ms <= maxMs; ms += 16.67) {
      ctx.beginPath(); ctx.moveTo(padL, y(ms)); ctx.lineTo(${width} - padR, y(ms)); ctx.stroke();
    }

    const slot = frames.length ? chartW / frames.length : chartW;
    const barW = Math.max(1, slot - 1);
    frames.forEach((f, i) => {
      ctx.fillStyle = f.totalMs > 32 ? '#E5484D' : f.totalMs > 16.67 ? '#F5A623' : '#46A758';
      const x = padL + i * slot;
      ctx.fillRect(x, y(f.totalMs), barW, (${height} - padB) - y(f.totalMs));
    });

    const line = (ms, color, text) => {
      ctx.strokeStyle = color; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(padL, y(ms)); ctx.lineTo(${width} - padR, y(ms)); ctx.stroke();
      ctx.fillStyle = color; ctx.font = '16px sans-serif';
      ctx.fillText(text, padL + 6, y(ms) - 8);
    };
    line(16.67, '#46A758', '16,67 ms (60 FPS)');
    if (maxMs > 33.3) line(33.3, '#E5484D', '33,3 ms (30 FPS)');

    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 28px sans-serif';
    ctx.fillText('Frame chart — ' + ${JSON.stringify(data.label)}, 56, 48);
    ctx.fillStyle = '#B6C2CC';
    ctx.font = '16px sans-serif';
    ctx.fillText(
      ${JSON.stringify(
        `${data.scroll.frames} frame • rata-rata ${data.scroll.avgTotalMs} ms • p90 ${data.scroll.p90TotalMs} ms • max ${data.scroll.maxTotalMs} ms • kuning ${data.scroll.yellowFrames} • merah ${data.scroll.redFrames}`,
      )},
      56, 84);
    ctx.fillStyle = '#8A98A3';
    ctx.font = '14px sans-serif';
    ctx.fillText(
      ${JSON.stringify(
        `${data.notesInRepository} catatan di repository • ${data.rowsFetched} baris dimuat • startup ${Math.round(data.startupMs)} ms • muat daftar ${Math.round(data.notesLoadMs)} ms`,
      )},
      56, ${height} - 32);
  </script></body></html>`;
}
