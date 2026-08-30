// pdfjs-dist (6.x) calls Map.prototype.getOrInsertComputed, part of the very
// recent "Map Upsert" proposal. Browsers that don't yet ship it (still
// common as of writing) don't throw — the call silently never resolves
// inside pdf.js's internals, which otherwise hangs page.render() forever
// with no error. Polyfilling the standard, spec'd behavior avoids depending
// on users already having a bleeding-edge browser for a routine PDF render.
if (typeof (Map.prototype as unknown as Record<string, unknown>).getOrInsertComputed !== 'function') {
  Object.defineProperty(Map.prototype, 'getOrInsertComputed', {
    value: function <K, V>(this: Map<K, V>, key: K, callback: (key: K) => V): V {
      if (this.has(key)) return this.get(key) as V;
      const value = callback(key);
      this.set(key, value);
      return value;
    },
    writable: true,
    configurable: true,
  });
}
