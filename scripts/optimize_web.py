"""Keep the unchanged Godot runtime reusable across game updates."""
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

root = Path(sys.argv[1])
html_path = root / "index.html"
html = html_path.read_text()
match = re.search(r"const GODOT_CONFIG = (.*?);", html)
config = json.loads(match[1])
old = config["executable"]
runtime_files = sorted(p for p in root.glob(old + ".*") if p.suffix in (".wasm", ".js"))
digest = hashlib.sha256()
for p in runtime_files:
    digest.update(p.read_bytes())
runtime = "engine-" + digest.hexdigest()[:16]
pack_path = root / (old + ".pck")
pack = "cards-" + hashlib.sha256(pack_path.read_bytes()).hexdigest()[:16] + ".pck"
for p in runtime_files:
    p.rename(root / p.name.replace(old, runtime, 1))
pack_path.rename(root / pack)
html = html.replace(old + ".js", runtime + ".js")
config["executable"] = runtime
config["mainPack"] = pack
config["fileSizes"] = {runtime + ".wasm": (root / (runtime + ".wasm")).stat().st_size,
                       pack: (root / pack).stat().st_size}
html = html.replace(match[0], "const GODOT_CONFIG = " + json.dumps(config) + ";")
html = html.replace('<html lang="en">', '<html lang="pt-BR">')
html = html.replace('initial-scale=1.0"', 'initial-scale=1.0, viewport-fit=cover"')
# Godot skips bus effects for web samples, so the page limits the final mix itself:
# loud, overlapping hits stay clean instead of clipping.
limiter_script = """
<script>
(() => {
  if (!window.AudioNode || !window.DynamicsCompressorNode) return;
  const connect = AudioNode.prototype.connect;
  const limiters = new WeakMap();
  AudioNode.prototype.connect = function (target, ...rest) {
    if (!(target instanceof AudioDestinationNode)) return connect.call(this, target, ...rest);
    let limiter = limiters.get(target);
    if (!limiter) {
      limiter = new DynamicsCompressorNode(target.context, {threshold: -7, knee: 5, ratio: 20, attack: 0.002, release: 0.12});
      const trim = new GainNode(target.context, {gain: 0.80});
      connect.call(limiter, trim);
      connect.call(trim, target);
      limiters.set(target, limiter);
    }
    connect.call(this, limiter, ...rest);
    return target;
  };
})();
</script>
"""
html = html.replace("<head>", "<head>" + limiter_script, 1)
# Cache only immutable, content-addressed game downloads. Storage failures must
# never prevent play (private browsing, quota limits, unsupported Cache API).
cache_script = """
<script>
(() => {
  if (!window.caches) return;
  const originalFetch = window.fetch.bind(window);
  const names = ASSET_NAMES;
  const urls = new Set(names.map(name => new URL(name, location.href).href));
  const cacheName = 'dungeon-downloads-v1';
  const writes = [];
  window.dungeonDownloadsReady = Promise.resolve();
  window.fetch = async function(input, options) {
    const url = new URL(typeof input === 'string' ? input : input.url, location.href).href;
    if (!urls.has(url) || (options && options.method && options.method !== 'GET'))
      return originalFetch(input, options);
    let cache;
    try {
      cache = await caches.open(cacheName);
      const saved = await cache.match(url);
      if (saved) return saved;
    } catch (_) {}
    const response = await originalFetch(input, options);
    if (cache && response.ok) {
      // Read the whole copy first: a streamed write of the engine could stay open forever.
      const copy = response.clone();
      const write = copy.arrayBuffer().then(body => cache.put(url, new Response(body, {headers: {'Content-Type': copy.headers.get('Content-Type') || ''}}))).then(async () => {
        // Keep the current pack/runtime; remove stale versions after replacement.
        for (const key of await cache.keys())
          if (!urls.has(key.url)) await cache.delete(key);
      }).catch(() => {});
      writes.push(write);
      window.dungeonDownloadsReady = Promise.all(writes);
    }
    return response;
  };
})();
</script>
""".replace("ASSET_NAMES", json.dumps([runtime + ".wasm", pack]))
html = html.replace('<script src="', cache_script + '\n<script src="', 1)
html = html.replace('</style>', '''
#status { background: radial-gradient(ellipse at center, #2b2350, #100c16 75%); }
#status-splash { display: none; }
#loading-title { margin: 0 0 12px; color: #f2cf85; font: bold 28px Georgia, serif; text-align: center; }
#loading-title img { display: block; width: min(78vw, 420px, 70vh); height: auto; }
#loading-detail { color: #d2c3ac; font: 14px system-ui, sans-serif; text-align: center; max-width: 290px; line-height: 1.6; }
#status-progress { position: static; width: 65%; max-width: 320px; margin-top: 24px; accent-color: #dba94c; }
</style>''', 1)
html = html.replace('<progress id="status-progress">', '<h1 id="loading-title"><img src="pwa/logo.webp" width="992" height="700" alt="Duelo das Lendas"></h1><p id="loading-detail" role="status">Convocando as lendas…<br>A primeira abertura precisa baixar o jogo.</p><progress id="status-progress">')
html = html.replace('statusProgress.max = total;', '''statusProgress.max = total;
          const percent = Math.min(100, Math.floor(current / total * 100));
          const detail = document.getElementById('loading-detail');
          if (detail) detail.textContent = percent >= 100
            ? 'Preparando o tabuleiro…' : 'Carregando o jogo… ' + percent + '%';''')
pwa_source = Path(__file__).resolve().parents[1] / "web" / "pwa"
icons = [
    {"src": "pwa/icon-192.png", "sizes": "192x192", "purpose": "any"},
    {"src": "pwa/icon-512.png", "sizes": "512x512", "purpose": "any"},
    {"src": "pwa/icon-maskable.png", "sizes": "512x512", "purpose": "maskable"},
]
for icon in icons:
    icon["type"] = "image/png"
(root / "pwa").mkdir(exist_ok=True)
brand_files = sorted([*pwa_source.glob("*.png"), *pwa_source.glob("*.webp")])
for source in brand_files:
    shutil.copyfile(source, root / "pwa" / source.name)
manifest = {
    "id": "./", "name": "Duelo das Lendas", "short_name": "Duelo das Lendas",
    "start_url": "./", "scope": "./", "lang": "pt-BR",
    "display": "standalone", "orientation": "any",
    "background_color": "#17121b", "theme_color": "#17121b", "icons": icons,
}
(root / "manifest.webmanifest").write_text(json.dumps(manifest, ensure_ascii=False))
html = re.sub(r'<link[^>]+rel="apple-touch-icon"[^>]*>', '', html)
html = html.replace(old + ".icon.png", "pwa/icon-192.png")
html = html.replace("</body>", """<script>
if ('serviceWorker' in navigator) {
  const canvas = document.getElementById('canvas');
  const register = async () => {
    await window.dungeonDownloadsReady;
    navigator.serviceWorker.register('./service-worker.js').catch(() => {});
  };
  const observer = new MutationObserver(() => {
    if (!document.getElementById('status')) {
      observer.disconnect();
      register();
    }
  });
  observer.observe(canvas.parentNode, {childList: true});
  if (!document.getElementById('status')) {
    observer.disconnect();
    register();
  }
}
</script></body>""")
files = ["index.html", "manifest.webmanifest", pack] + [
    p.name for p in root.glob(runtime + ".*")
] + ["pwa/" + p.name for p in brand_files]
# Include the export's loading image for offline fallback.
files += [p.name for p in root.glob(old + ".png")]
worker = (pwa_source / "service-worker.js").read_text()
version = hashlib.sha256((worker + html + pack + runtime + old).encode()).hexdigest()[:16]
(root / "service-worker.js").write_text(
    worker.replace("__VERSION__", version).replace("__FILES__", json.dumps(files))
)
html = html.replace("</head>", """<link rel="manifest" href="manifest.webmanifest">
<link rel="apple-touch-icon" href="pwa/apple-touch-icon.png">
<meta name="theme-color" content="#17121b">
<meta name="description" content="Jogo de cartas tático com duelos em tempo real.">
<meta name="apple-mobile-web-app-title" content="Duelo das Lendas">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<style>:root{--safe-top:env(safe-area-inset-top,0px);--safe-right:env(safe-area-inset-right,0px);--safe-bottom:env(safe-area-inset-bottom,0px);--safe-left:env(safe-area-inset-left,0px)}</style>
</head>""")
html_path.write_text(html)
print(json.dumps({"runtime": runtime, "pack": pack, "packBytes": config["fileSizes"][pack]}))
