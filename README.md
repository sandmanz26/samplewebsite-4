# VectorLab for Figma

A Figma plugin bringing [VectorLab](https://github.com/sandmanz26/samplewebsite-4/tree/vectorlab)'s
three designer tools — PNG → SVG, background removal, and AI/PDF → SVG —
directly into Figma, working on a selected layer or an uploaded file, with
results inserted straight onto the canvas.

## Loading it into Figma

1. `npm install && npm run build` (produces `dist/index.html` and `dist/code.js`)
2. In the Figma desktop app: **Plugins → Development → Import plugin from manifest…**,
   pick `manifest.json` at the repo root.
3. Run it from **Plugins → Development → VectorLab**.

Figma assigns the plugin's `id` on import for local development; nothing in
this repo needs editing for that.

## How it's structured

Figma plugins have two separate JS contexts that only talk to each other
through `postMessage`:

- **`src/code.ts`** — the "plugin sandbox." Has the `figma` API (read the
  selection, create nodes, insert images) but no DOM, no `fetch`-able
  external files, and — critically — runs as a **plain script**, not a
  module. It's compiled by its own `tsconfig.plugin.json` into a single
  `dist/code.js` with zero `import`/`export` statements; the message types
  it needs are duplicated by hand from `src/shared/messages.ts` rather than
  imported, specifically so nothing reintroduces module syntax into that
  output.
- **`src/App.tsx` + `src/ui/`** — the UI, rendered in a sandboxed iframe.
  Has the DOM, WebAssembly, and Web Workers, but no `figma` API. This is
  where the actual PNG→SVG tracing, background removal, and PDF rendering
  run — same libraries and the same core logic as the
  [VectorLab web app](https://github.com/sandmanz26/samplewebsite-4/tree/vectorlab)
  (`lib/trace.ts`, `lib/pdf.ts`, `lib/canvas.ts`, `lib/polyfills.ts` are
  carried over essentially unchanged), with the layout narrowed to fit a
  ~420px plugin panel and a "Use selected layer" entry point added
  alongside the file-upload dropzone.
- **`src/ui/lib/pluginBridge.ts`** / **`src/ui/lib/useFigmaSelection.ts`** —
  the messaging glue: reading the current selection's image fill, and
  inserting a traced SVG (`figma.createNodeFromSvg`) or a processed PNG
  (`figma.createImage` + a fill) back onto the canvas.

Figma loads the UI as one HTML file with nothing behind it — no dev server,
no separate asset files it will fetch. `vite-plugin-singlefile` inlines the
whole UI bundle (JS + CSS) into `dist/index.html` for that reason.

## Two things that don't show up in the web app and cost real debugging time

- **The PDF worker can't be a separate file.** The web app points
  `pdfjs-dist` at its worker via a `?url` import — a real file the browser
  fetches. With no server to fetch anything from here, `src/ui/lib/pdf.ts`
  instead imports the worker's source as raw text (`?raw`) and hands
  `pdfjs-dist` a `Blob` URL built from it at runtime, so the worker stays
  self-contained inside the one HTML file.
- **`onnxruntime-web`'s default import embeds a ~24MB WASM binary as
  base64**, specifically for single-file bundler consumers that don't
  configure a custom WASM path — which made an early build of this plugin
  128MB. `@imgly/background-removal` (the background-removal library)
  always overrides `ort.env.wasm.wasmPaths` to fetch from its own CDN
  before it does anything else, so that embedded fallback is never actually
  used — it's pure dead weight here. `vite.config.ts` aliases
  `onnxruntime-web` to the non-"bundle" build variant (which fetches its
  WASM by URL instead of embedding it), which alone took the built plugin
  from 128MB to 4.7MB with no behavior change.

## Network access

`manifest.json` declares `https://staticimgly.com` under `networkAccess` —
the only external request any of these tools make, fetching background
removal's ONNX model and WASM runtime (not sending any user data out).
Everything else, including all PNG→SVG tracing and PDF rendering, runs
fully offline.

## Verification

- `npx tsc -b` (UI) and `npx tsc -p tsconfig.plugin.json --noEmit` (plugin
  sandbox) both pass.
- `npm run build` produces a 4.7MB `dist/index.html` and a `dist/code.js`
  with no `import`/`export` statements (checked with `node --check` and by
  parsing it as a plain script via `new Function(...)`, both of which the
  real Figma sandbox also requires).
- The built UI was smoke-tested in headless Chromium (outside Figma, so
  `figma.*` calls are inert no-ops there by design): uploaded a generated
  PNG through PNG → SVG and a generated PDF through AI → SVG and confirmed
  both trace to a visible `<svg>` with zero console errors; confirmed all
  three tabs mount cleanly; confirmed Remove Background reaches its CDN
  fetch (and fails there only because this sandbox's headless browser isn't
  routed through the proxy needed to reach the public internet — the exact
  same environment limitation hit while building the web app, not a plugin
  bug).
- **Not verified**: actual behavior inside Figma itself (`figma.currentPage.selection`,
  `createNodeFromSvg`, `createImage`, and the resulting inserted
  nodes) — there's no way to run the real Figma desktop/web runtime in this
  environment. Worth a manual pass — select a layer, try "Use selected
  layer" on each tool, confirm the inserted SVG/image lands correctly —
  before relying on it.
