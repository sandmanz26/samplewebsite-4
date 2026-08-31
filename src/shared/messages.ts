// Message protocol between the plugin sandbox (code.ts, has the `figma`
// API but no DOM) and the UI iframe (has the DOM/WASM/Workers, but no
// `figma` API). Both sides only exchange plain, structured-cloneable data.

export type UiToPluginMessage =
  | { type: 'request-selected-image' }
  | { type: 'insert-svg'; svg: string; name: string }
  | { type: 'insert-image'; bytes: Uint8Array; name: string; width: number; height: number }
  | { type: 'resize'; width: number; height: number };

export type PluginToUiMessage =
  | { type: 'selected-image'; bytes: Uint8Array; name: string }
  | { type: 'no-image-selected' }
  | { type: 'insert-error'; message: string };
