import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';

const PORT = Number(process.env.PORT || 3000);
const ROOT_DIR = process.cwd();

const APK_CANDIDATES = [
  {
    fileName: 'Vyron-flutter-preview-debug.apk',
    variant: 'preview-debug',
    applicationId: 'com.marcuszorzetti.vyron.preview',
    paths: [
      path.join(ROOT_DIR, 'apk-flutter-output', 'Vyron-flutter-preview-debug.apk'),
      path.join(
        ROOT_DIR,
        'vyron_flutter',
        'build',
        'app',
        'outputs',
        'flutter-apk',
        'app-preview-debug.apk',
      ),
    ],
  },
  {
    fileName: 'Vyron-flutter-release-signed.apk',
    variant: 'official-release-signed',
    applicationId: 'com.marcuszorzetti.vyron',
    paths: [
      path.join(ROOT_DIR, 'apk-flutter-output', 'Vyron-flutter-release-signed.apk'),
      path.join(
        ROOT_DIR,
        'vyron_flutter',
        'build',
        'app',
        'outputs',
        'flutter-apk',
        'app-official-release.apk',
      ),
    ],
  },
];

function findBuiltApks() {
  const found = [];
  for (const candidate of APK_CANDIDATES) {
    const existingPath = candidate.paths.find((p) => fs.existsSync(p));
    if (!existingPath) continue;
    const stat = fs.statSync(existingPath);
    const hash = crypto
      .createHash('sha256')
      .update(fs.readFileSync(existingPath))
      .digest('hex');
    found.push({
      fileName: candidate.fileName,
      variant: candidate.variant,
      applicationId: candidate.applicationId,
      fullPath: existingPath,
      relativePath: path.relative(ROOT_DIR, existingPath),
      sizeBytes: stat.size,
      sha256: hash,
    });
  }
  return found;
}

function formatBytes(bytes) {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

function escapeHtml(text) {
  return String(text)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

function renderHtml(apks) {
  const apkCards = apks.length
    ? apks
        .map(
          (apk) => `
          <div class="card apk-card">
            <div class="apk-header">
              <div>
                <div class="badge">${escapeHtml(apk.variant)}</div>
                <h2>${escapeHtml(apk.fileName)}</h2>
                <p class="mono muted">${escapeHtml(apk.applicationId)}</p>
              </div>
              <a class="btn-primary" href="/download/${encodeURIComponent(apk.fileName)}">
                Baixar APK (${escapeHtml(formatBytes(apk.sizeBytes))})
              </a>
            </div>
            <dl class="meta-grid">
              <div>
                <dt>Caminho local</dt>
                <dd class="mono">${escapeHtml(apk.relativePath)}</dd>
              </div>
              <div>
                <dt>Tamanho</dt>
                <dd class="mono">${apk.sizeBytes.toLocaleString('pt-BR')} bytes (${escapeHtml(formatBytes(apk.sizeBytes))})</dd>
              </div>
              <div class="span-2">
                <dt>SHA-256</dt>
                <dd class="mono">${escapeHtml(apk.sha256)}</dd>
              </div>
            </dl>
          </div>`,
        )
        .join('')
    : `
      <div class="card">
        <h2>Nenhum APK compilado ainda neste runtime</h2>
        <p class="muted">
          Execute <span class="mono">flutter build apk --debug --flavor preview</span> dentro de
          <span class="mono">vyron_flutter/</span> para disponibilizar o download direto aqui.
        </p>
      </div>`;

  return `<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Vyron Flutter — Distribuição Android APK</title>
  <style>
    :root {
      color-scheme: dark;
      --bg: #101216;
      --surface: #1A1E24;
      --border: #292E36;
      --cobalt: #315FEA;
      --cobalt-hover: #254EDB;
      --text: #F1F2F3;
      --muted: #AEB7C2;
      --emerald: #10B981;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.5;
      padding: 32px 20px;
    }
    .container { max-width: 860px; margin: 0 auto; }
    .topbar {
      display: flex;
      align-items: center;
      gap: 14px;
      margin-bottom: 24px;
      padding-bottom: 18px;
      border-bottom: 1px solid var(--border);
    }
    .brand-mark {
      width: 40px;
      height: 40px;
      border-radius: 8px;
      background: var(--surface);
      border: 1px solid var(--border);
      object-fit: contain;
      padding: 6px;
    }
    h1 { margin: 0; font-size: 20px; font-weight: 600; letter-spacing: -0.02em; }
    h2 { margin: 6px 0 2px; font-size: 16px; font-weight: 600; }
    .muted { color: var(--muted); font-size: 13px; margin: 0; }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 12px; word-break: break-all; }
    .card {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 8px;
      padding: 20px;
      margin-bottom: 16px;
    }
    .apk-header {
      display: flex;
      flex-wrap: wrap;
      gap: 16px;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 16px;
    }
    .badge {
      display: inline-block;
      font-size: 11px;
      font-weight: 600;
      padding: 3px 8px;
      border-radius: 4px;
      background: rgba(49, 95, 234, 0.16);
      color: #8BA8FF;
      border: 1px solid rgba(49, 95, 234, 0.35);
    }
    .btn-primary {
      display: inline-block;
      background: var(--cobalt);
      color: #fff;
      text-decoration: none;
      font-size: 13px;
      font-weight: 600;
      padding: 10px 16px;
      border-radius: 6px;
      transition: background 150ms ease;
    }
    .btn-primary:hover { background: var(--cobalt-hover); }
    .meta-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 12px;
      margin: 0;
      padding-top: 14px;
      border-top: 1px solid var(--border);
    }
    .span-2 { grid-column: 1 / -1; }
    dt { font-size: 11px; color: var(--muted); text-transform: uppercase; letter-spacing: 0.04em; margin-bottom: 3px; }
    dd { margin: 0; }
    .status-dot { color: var(--emerald); font-weight: 600; font-size: 12px; }
  </style>
</head>
<body>
  <main class="container">
    <header class="topbar">
      <img class="brand-mark" src="/brand-mark.png" alt="Vyron" />
      <div>
        <h1>Vyron Flutter — Portal de Build & Distribuição Android APK</h1>
        <p class="muted">Projeto nativo isolado em <span class="mono">vyron_flutter/</span> · Identidade Graphite & Cobalt</p>
      </div>
    </header>
    ${apkCards}
    <section class="card">
      <div class="status-dot">Servidor local ativo na porta ${PORT}</div>
      <p class="muted" style="margin-top:6px;">
        O código-fonte completo do aplicativo móvel está exclusivamente em <span class="mono">vyron_flutter/</span>
        e a automação CI oficial de geração de APK está configurada em <span class="mono">.github/workflows/flutter-android-apk.yml</span>.
      </p>
    </section>
  </main>
</body>
</html>`;
}

const server = http.createServer((req, res) => {
  const urlPath = (req.url || '/').split('?')[0];

  if (urlPath === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ ok: true, service: 'vyron-flutter-apk-server' }));
    return;
  }

  if (urlPath === '/brand-mark.png') {
    const iconPath = path.join(
      ROOT_DIR,
      'vyron_flutter',
      'assets',
      'branding',
      'vyron_mark_foreground.png',
    );
    if (fs.existsSync(iconPath)) {
      res.writeHead(200, { 'Content-Type': 'image/png' });
      fs.createReadStream(iconPath).pipe(res);
      return;
    }
  }

  if (urlPath.startsWith('/download/')) {
    const requestedName = decodeURIComponent(urlPath.slice('/download/'.length));
    const apks = findBuiltApks();
    const match = apks.find((item) => item.fileName === requestedName);
    if (!match) {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('APK não encontrado no momento.');
      return;
    }
    res.writeHead(200, {
      'Content-Type': 'application/vnd.android.package-archive',
      'Content-Length': String(match.sizeBytes),
      'Content-Disposition': `attachment; filename="${match.fileName}"`,
      'Cache-Control': 'no-store',
    });
    fs.createReadStream(match.fullPath).pipe(res);
    return;
  }

  const apks = findBuiltApks();
  const html = renderHtml(apks);
  res.writeHead(200, {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(html);
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`Vyron Flutter APK distribution server listening on http://0.0.0.0:${PORT}`);
});
