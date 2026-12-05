const VERSION = "__VERSION__";
const CACHE = "dungeon-pwa-" + VERSION;
const ROOT = self.registration.scope;
const FILES = __FILES__.map(path => new URL(path, ROOT).href);
const INDEX = new URL("index.html", ROOT).href;

self.addEventListener("install", event => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    const downloads = await caches.open("dungeon-downloads-v1");
    await Promise.all(FILES.map(async url => {
      const saved = /\.(wasm|pck)$/.test(url) && await downloads.match(url);
      if (saved) await cache.put(url, saved);
      else await cache.add(new Request(url, {cache: "reload"}));
    }));
    await self.skipWaiting();
  })());
});

self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith("dungeon-pwa-") && name !== CACHE) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", event => {
  const {request} = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);
  if (request.mode === "navigate" && (url.pathname === new URL(ROOT).pathname || url.pathname === new URL(INDEX).pathname)) {
    event.respondWith(fetch(request).catch(async () => (await caches.open(CACHE)).match(INDEX)));
  } else if (FILES.includes(url.href)) {
    event.respondWith((async () => (await (await caches.open(CACHE)).match(request)) || fetch(request))());
  }
});
