# VectorLab

A no-backend web toolkit for designers: PNG → SVG, background removal, and
AI/PDF → SVG. Everything runs client-side — nothing is uploaded anywhere.

A companion Figma plugin bringing these same three tools into Figma itself
lives on the
[`vectorlab-figma-plugin`](https://github.com/sandmanz26/samplewebsite-4/tree/vectorlab-figma-plugin)
branch.

## Tools

- **PNG → SVG** (`src/tools/PngToSvgTool.tsx`) — raster-to-vector tracing via
  [imagetracerjs](https://github.com/jankovicsandras/imagetracerjs), with 8
  style presets and controls for color count, line/curve precision,
  despeckling, pre-blur, stroke width, output scale, corner style, and
  transparency flattening.
- **Remove Background** (`src/tools/RemoveBackgroundTool.tsx`) —
  [@imgly/background-removal](https://github.com/imgly/background-removal-js)
  running an ONNX segmentation model entirely in-browser via WebAssembly.
  Three model-quality presets, and a matte-color picker (transparent, white,
  black, or a couple of solid colors) for the exported PNG.
- **AI → SVG** (`src/tools/AiToSvgTool.tsx`) — accepts `.ai` or `.pdf` files.
  Illustrator has saved `.ai` files with an embedded, standards-compliant
  PDF stream since CS (the "PDF compatibility" option, on by default), so
  [pdf.js](https://mozilla.github.io/pdf.js/) can open most real-world `.ai`
  files. The page/artboard is rendered to a raster canvas at an adjustable
  resolution, then run through the same tracing engine as PNG → SVG. This
  traces the artwork's *appearance*, not Illustrator's original vector
  paths — there's no way to parse Illustrator's native path data outside
  Illustrator itself. For pixel-perfect path reuse, export SVG from
  Illustrator directly; use this tool when you only have the `.ai` file.

PNG → SVG and AI → SVG share the same tracing controls and options
(`src/components/TraceControls.tsx`, `src/lib/trace.ts`) since they're the
same underlying operation once the source is a raster image.

## Getting started

```bash
npm install
npm run dev
```

`npm run build` produces a fully static `dist/` — deploy it anywhere that
serves static files (no server-side code exists).

## Notable implementation details

- **pdf.js version pin.** `pdfjs-dist` 5.6.83–6.2.107 has a known high-severity
  arbitrary-JS-execution advisory for malicious PDFs
  ([GHSA-hq66-cqwq-w95j](https://github.com/advisories/GHSA-hq66-cqwq-w95j)),
  which matters here since this tool exists specifically to open
  user-supplied `.ai`/`.pdf` files. We're pinned to `^6.2.108` (the fix).
- **`Map.prototype.getOrInsertComputed` polyfill** (`src/lib/polyfills.ts`).
  pdf.js 6.x's rendering path calls this very recent Map method (from the
  "Map Upsert" TC39 proposal). On a browser that doesn't have it yet, the
  call doesn't throw — `page.render()` just never resolves, with no error
  anywhere. The polyfill implements the spec'd behavior in ~6 lines rather
  than requiring every user to already be on a bleeding-edge browser to
  render a PDF.
- **Background removal's model download.** The ONNX segmentation model
  (~40–80 MB depending on the quality preset) is fetched from IMG.LY's CDN
  on first use and cached by the browser after that — this is the one
  network request any of these tools make, and it's fetching a static model
  file, not sending the user's image anywhere.
- **Traced SVGs have no `width`/`height` attribute** (only a `viewBox`), so
  the preview panels give them an explicit sized box to fill
  (`src/components/SvgOutputPanel.tsx`) — without it they render at 0×0.
- **Per-tool code splitting.** Each tool pulls in a large, independent
  library (imagetracerjs, background-removal + onnxruntime-web, pdf.js).
  They're lazy-loaded per tab in `App.tsx` so visiting one tool doesn't
  download all three.
- **`onnxruntime-web` alias in `vite.config.ts`.** Its default ESM export
  resolves to a "bundle" variant that embeds a ~24 MB WASM binary directly
  in the JS, for bundler consumers who don't configure a custom WASM path.
  `@imgly/background-removal` always overrides `ort.env.wasm.wasmPaths` to
  its own CDN before initializing, so that embedded copy is never actually
  used — it was pure dead weight sitting in every build's `dist/`. Aliasing
  to the non-"bundle" variant (which fetches its WASM by URL instead of
  embedding it) dropped the built `dist/` from ~27 MB to ~4.3 MB with no
  behavior change; found this while building the companion
  [Figma plugin](https://github.com/sandmanz26/samplewebsite-4/tree/vectorlab-figma-plugin),
  where the same embedded binary made an early single-file build 128 MB.

## Verification

- `npx tsc -b` passes.
- `npm run build` produces a clean static bundle (~4.3 MB `dist/`).
- `npm audit` reports 0 vulnerabilities.
- End-to-end smoke-tested in headless Chromium: uploaded a generated PNG
  through PNG → SVG and confirmed a traced `<svg>` renders; uploaded a
  generated PDF through AI → SVG and confirmed the same. Remove Background's
  UI was verified to mount and accept a file; the actual model inference
  wasn't exercised in this environment (no way to confirm the ~40–80 MB CDN
  fetch completes here) — worth a manual pass before relying on it.
