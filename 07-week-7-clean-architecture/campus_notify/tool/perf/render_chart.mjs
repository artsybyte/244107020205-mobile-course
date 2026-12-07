// Render ulang frame chart dari file JSON yang sudah ada.
// Pemakaian: node tool/perf/render_chart.mjs build/perf/baseline.json

import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright-core');

const input = process.argv[2];
if (!input) {
  console.error('Pemakaian: node tool/perf/render_chart.mjs <file.json>');
  process.exit(1);
}

const report = JSON.parse(fs.readFileSync(input, 'utf8'));
const output = input.replace(/\.json$/, '-frame-chart.png');

const browser = await chromium.launch({ channel: 'chrome', headless: true });
const page = await browser.newPage({
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: 1,
});
page.on('pageerror', (error) => console.error('chart error:', error));
await page.setContent(chartHtml(report), { waitUntil: 'load' });
await page.waitForTimeout(300);
await page.screenshot({ path: output });
await browser.close();
console.log(`Tersimpan: ${output}`);

function chartHtml(data) {
  const frames = data.frames ?? [];
  const stats = data.scroll;
  // Skala dipotong di 100 ms agar jank harian tetap terbaca; frame di atasnya
  // digambar sebagai batang penuh berwarna merah dengan penanda.
  const cap = Math.max(50, Math.min(100, Math.ceil((stats.maxTotalMs ?? 50) / 10) * 10));
  const height = 720;
  const width = 1280;
  return `<!doctype html><html><body style="margin:0;background:#101418">
  <canvas id="c" width="${width}" height="${height}"></canvas>
  <script>
    const frames = ${JSON.stringify(frames)};
    const cap = ${cap};
    const c = document.getElementById('c');
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#101418';
    ctx.fillRect(0, 0, ${width}, ${height});
    const padL = 56, padR = 40, padT = 132, padB = 72;
    const chartW = (${width} - padR) - padL, chartH = (${height} - padB) - padT;
    const y = (ms) => (${height} - padB) - (Math.min(ms, cap) / cap) * chartH;

    ctx.strokeStyle = '#263038';
    ctx.lineWidth = 1;
    for (let ms = 16.67; ms < cap; ms += 16.67) {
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
      if (ms >= cap) return;
      ctx.strokeStyle = color; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(padL, y(ms)); ctx.lineTo(${width} - padR, y(ms)); ctx.stroke();
      ctx.fillStyle = color; ctx.font = '16px sans-serif';
      ctx.fillText(text, padL + 6, y(ms) - 8);
    };
    line(16.67, '#46A758', '16,67 ms (60 FPS)');
    line(33.3, '#E5484D', '33,3 ms (30 FPS)');

    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 28px sans-serif';
    ctx.fillText('Frame chart — ' + ${JSON.stringify(data.label)}, 56, 48);
    ctx.fillStyle = '#B6C2CC';
    ctx.font = '16px sans-serif';
    ctx.fillText(
      ${JSON.stringify(
        `${stats.frames} frame • rata-rata ${stats.avgTotalMs} ms • p90 ${stats.p90TotalMs} ms • max ${stats.maxTotalMs} ms • kuning ${stats.yellowFrames} • merah ${stats.redFrames}`,
      )},
      56, 84);
    ctx.fillStyle = '#8A98A3';
    ctx.font = '14px sans-serif';
    ctx.fillText(
      ${JSON.stringify(
        `${data.notesInRepository} catatan di repository • ${data.rowsFetched} baris dimuat • startup ${Math.round(data.startupMs)} ms • muat daftar ${Math.round(data.notesLoadMs)} ms • skala 0–${cap} ms`,
      )},
      56, ${height} - 32);
  </script></body></html>`;
}

