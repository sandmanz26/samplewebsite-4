import { fileURLToPath } from 'node:url'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), tailwindcss()],
  worker: {
    format: 'es',
  },
  resolve: {
    alias: {
      // onnxruntime-web's default ESM export condition resolves to the
      // "bundle" variant, which embeds its ~24MB WASM binary directly in
      // the JS for bundler consumers that don't configure a custom WASM
      // path. @imgly/background-removal always overrides
      // `ort.env.wasm.wasmPaths` to its own CDN before initializing, so
      // that embedded fallback is never actually fetched — it's dead
      // weight in the build output. The non-"bundle" variant fetches its
      // WASM by URL at runtime instead of embedding it, with identical
      // behavior here.
      'onnxruntime-web/webgpu': fileURLToPath(
        new URL('./node_modules/onnxruntime-web/dist/ort.webgpu.min.mjs', import.meta.url)
      ),
      'onnxruntime-web': fileURLToPath(new URL('./node_modules/onnxruntime-web/dist/ort.min.mjs', import.meta.url)),
    },
  },
})
