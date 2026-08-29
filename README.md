# Sketchpad

A Procreate-style drawing app built with React Native (Expo) + Skia.
Pressure-sensitive brushes, pinch/pan canvas navigation, undo/redo, and a
custom HSV color picker — deliberately without Procreate's layers or
multi-file project browser. See [Scope](#scope) for why.

## Stack

- **Expo (SDK 57) + TypeScript** — managed workflow, runs on iOS and Android
  from one codebase.
- **`@shopify/react-native-skia`** — GPU-accelerated canvas rendering. Every
  stroke is a stamped (dab-based) path so brush pressure can vary the radius
  smoothly, similar to a real brush engine.
- **`react-native-gesture-handler` + `react-native-reanimated`** — drawing,
  pinch/pan canvas navigation, and Procreate's 2-finger-tap-undo /
  3-finger-tap-redo gestures, composed so a 1-finger touch always draws and
  2+ fingers always navigate or trigger a shortcut.
- **Zustand** — single in-memory document store (strokes, tool, brush,
  color, undo/redo stack).
- **AsyncStorage** — autosaves the one canvas document on every change.

## Getting started

```bash
npm install
npm run ios      # or: npm run android
```

Requires a Mac + Xcode for `ios`, or Android Studio / a device for
`android`. This project doesn't include a web build — Skia's web backend
needs its own WASM bootstrapping that the native targets don't, and the
product is scoped to mobile.

## Project layout

```
src/
  types.ts             Stroke / CanvasDocument data model
  engine/
    brushes.ts          Brush presets (pencil, ink pen, marker, airbrush)
    strokePath.ts        Turns a stroke's points into a stamped Skia path
    DrawingCanvas.tsx    The canvas: gestures, live stroke, committed strokes
  store/canvasStore.ts  Zustand store: document, undo/redo, tool state
  components/           Toolbar, ColorPicker, BrushPicker, SliderControl
  services/
    persistence.ts       Single-document autosave/load (AsyncStorage)
    export.ts             PNG snapshot + native share sheet
    figmaSync.ts           SVG serializer + notes on the Figma sync path
  screens/CanvasScreen.tsx  Wires it all together
```

## Scope

**No layers.** Every stroke lives in one flat list on the document and
draws directly onto the same canvas — including the eraser, which clears
pixels with a `blendMode: "clear"` paint rather than compositing a second
buffer. This is intentionally simpler than Procreate's per-layer
compositing; strokes are still stored as full vector data, so if layers
become a real requirement later, they can be added as a grouping on top of
the existing stroke list without changing the data model.

**No multi-file / project browser.** There is exactly one canvas, persisted
under a single storage key (`src/services/persistence.ts`). No "create new
canvas" or gallery-of-projects screen exists.

Everything else Procreate has for a single canvas is here: multiple
brushes with pressure response, undo/redo (including the 2-/3-finger tap
gestures), a full HSV color picker with recent swatches, pinch-to-zoom and
two-finger pan, and share/export.

## Figma sync (planned)

Strokes are stored as vector point lists specifically so they can be handed
to Figma later instead of just flattened to a PNG. `figmaSync.ts` already
serializes the document to SVG; the remaining piece is a companion Figma
plugin to import that SVG (the public Figma REST API doesn't accept new
vector nodes today, so writing shapes into a file has to go through a
plugin). See the comment at the top of that file for the intended path,
including two-way sync once the plugin exists.

## Verification

- `npx tsc --noEmit` passes.
- `npx expo export --platform android` bundles cleanly (Metro + Hermes,
  1400+ modules, no errors).
- Not verified on a physical device/simulator in this environment (none
  available here) — worth a manual pass on a real iOS/Android device before
  shipping, particularly Apple Pencil pressure and the multi-finger
  gestures.
