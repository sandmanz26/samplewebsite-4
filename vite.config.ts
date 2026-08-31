import { fileURLToPath } from 'node:url'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { viteSingleFile } from 'vite-plugin-singlefile'
import { defineConfig } from 'vite'

// Figma loads the UI as one HTML file with no server behind it, so the
// whole bundle (JS + CSS) has to be inlined into index.html rather than
// referencing separate built assets.
export default defineConfig({
  plugins: [react(), tailwindcss(), viteSingleFile()],
  resolve: {
    alias: {
      // onnxruntime-web's default ESM export condition resolves to the
      // "bundle" variant, which embeds its ~24MB WASM binary as base64
      // directly in the JS specifically so bundler consumers don't need to
      // deal with a separate file — inflating a single-file build to
      // 100+MB. @imgly/background-removal always overrides
      // `ort.env.wasm.wasmPaths` to its own CDN before initializing
      // (dist/index.mjs), so that embedded fallback is never actually
      // used; pointing at the non-"bundle" variant (which fetches its wasm
      // by URL at runtime instead of inlining it) gets identical behavior
      // at a fraction of the size.
      'onnxruntime-web/webgpu': fileURLToPath(
        new URL('./node_modules/onnxruntime-web/dist/ort.webgpu.min.mjs', import.meta.url)
      ),
      'onnxruntime-web': fileURLToPath(new URL('./node_modules/onnxruntime-web/dist/ort.min.mjs', import.meta.url)),
    },
  },
  build: {
    target: 'es2017',
    chunkSizeWarningLimit: 2_000,
  },
})
