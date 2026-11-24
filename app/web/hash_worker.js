// Streaming SHA-256 of a stored model file, off the main thread.
// Request: {kind: 'opfs', name} | {kind: 'cache', cacheName, prefix} | {kind: 'blob', blob}
// Replies: {type: 'progress', verified} (at most every 100 ms), {type: 'done', hex, readMs, hashMs},
//          {type: 'error', message}.
'use strict';

const K = new Int32Array([
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98,
  0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8,
  0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819,
  0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
  0xc67178f2,
]);

class Sha256 {
  constructor() {
    this.h = new Int32Array([
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ]);
    this.w = new Int32Array(64);
    this.buf = new Uint8Array(64);
    this.fill = 0;
    this.length = 0;
  }

  _block(b, o) {
    const w = this.w;
    for (let i = 0; i < 16; i++, o += 4) {
      w[i] = (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
    }
    for (let i = 16; i < 64; i++) {
      const a = w[i - 15], c = w[i - 2];
      const s0 = ((a >>> 7) | (a << 25)) ^ ((a >>> 18) | (a << 14)) ^ (a >>> 3);
      const s1 = ((c >>> 17) | (c << 15)) ^ ((c >>> 19) | (c << 13)) ^ (c >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) | 0;
    }
    const h = this.h;
    let a = h[0], b1 = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
    for (let i = 0; i < 64; i++) {
      const S1 = ((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7));
      const ch = (e & f) ^ (~e & g);
      const t1 = (hh + S1 + ch + K[i] + w[i]) | 0;
      const S0 = ((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10));
      const maj = (a & b1) ^ (a & c) ^ (b1 & c);
      const t2 = (S0 + maj) | 0;
      hh = g; g = f; f = e; e = (d + t1) | 0; d = c; c = b1; b1 = a; a = (t1 + t2) | 0;
    }
    h[0] = (h[0] + a) | 0; h[1] = (h[1] + b1) | 0; h[2] = (h[2] + c) | 0; h[3] = (h[3] + d) | 0;
    h[4] = (h[4] + e) | 0; h[5] = (h[5] + f) | 0; h[6] = (h[6] + g) | 0; h[7] = (h[7] + hh) | 0;
  }

  update(bytes) {
    this.length += bytes.length;
    let i = 0;
    if (this.fill > 0) {
      while (this.fill < 64 && i < bytes.length) this.buf[this.fill++] = bytes[i++];
      if (this.fill < 64) return;
      this._block(this.buf, 0);
      this.fill = 0;
    }
    for (; i + 64 <= bytes.length; i += 64) this._block(bytes, i);
    while (i < bytes.length) this.buf[this.fill++] = bytes[i++];
  }

  hex() {
    const bits = this.length * 8;
    const pad = new Uint8Array(((this.fill < 56 ? 56 : 120) - this.fill) + 8);
    pad[0] = 0x80;
    const hi = Math.floor(bits / 0x100000000), lo = bits >>> 0;
    const n = pad.length;
    for (let k = 0; k < 4; k++) {
      pad[n - 8 + k] = (hi >>> (24 - 8 * k)) & 255;
      pad[n - 4 + k] = (lo >>> (24 - 8 * k)) & 255;
    }
    const len = this.length;
    this.update(pad);
    this.length = len;
    return Array.from(this.h, (x) => (x >>> 0).toString(16).padStart(8, '0')).join('');
  }
}

const CHUNK = 1024 * 1024;

async function* blobChunks(blob) {
  for (let start = 0; start < blob.size; start += CHUNK) {
    yield new Uint8Array(await blob.slice(start, start + CHUNK).arrayBuffer());
  }
}

async function* chunksOf(req) {
  if (req.kind === 'blob') {
    yield* blobChunks(req.blob);
  } else if (req.kind === 'opfs') {
    const root = await navigator.storage.getDirectory();
    const dir = await root.getDirectoryHandle('models');
    const file = await (await dir.getFileHandle(req.name)).getFile();
    yield* blobChunks(file);
  } else if (req.kind === 'cache') {
    const cache = await caches.open(req.cacheName);
    const paths = (await cache.keys()).map((r) => new URL(r.url).pathname).filter((p) => p.startsWith(req.prefix)).sort();
    for (const path of paths) {
      const response = await cache.match(path);
      if (!response || !response.body) continue;
      const reader = response.body.getReader();
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        yield value;
      }
    }
  } else {
    throw new Error('unknown source');
  }
}

async function run(req) {
  const sha = new Sha256();
  let verified = 0, lastReport = 0, readMs = 0, hashMs = 0;
  const iterator = chunksOf(req)[Symbol.asyncIterator]();
  for (;;) {
    let t = performance.now();
    const { done, value } = await iterator.next();
    readMs += performance.now() - t;
    if (done) break;
    t = performance.now();
    sha.update(value);
    hashMs += performance.now() - t;
    verified += value.length;
    if (t - lastReport >= 100) {
      lastReport = t;
      postMessage({ type: 'progress', verified });
    }
  }
  const t = performance.now();
  const hex = sha.hex();
  hashMs += performance.now() - t;
  postMessage({ type: 'progress', verified });
  postMessage({ type: 'done', hex, readMs: Math.round(readMs), hashMs: Math.round(hashMs) });
}

onmessage = (event) => {
  run(event.data).catch((e) => postMessage({ type: 'error', message: String((e && e.message) || e) }));
};
