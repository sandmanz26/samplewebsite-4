/// <reference types="@figma/plugin-typings" />

// Kept in sync by hand with src/shared/messages.ts (the UI side's copy of
// this protocol). Duplicated rather than imported so this file has no
// import/export statements at all — Figma's plugin sandbox runs `main` as a
// plain script, not a module, and a real `import` here would need a module
// system the sandbox doesn't provide.
type UiToPluginMessage =
  | { type: 'request-selected-image' }
  | { type: 'insert-svg'; svg: string; name: string }
  | { type: 'insert-image'; bytes: Uint8Array; name: string; width: number; height: number }
  | { type: 'resize'; width: number; height: number };

type PluginToUiMessage =
  | { type: 'selected-image'; bytes: Uint8Array; name: string }
  | { type: 'no-image-selected' }
  | { type: 'insert-error'; message: string };

figma.showUI(__html__, { width: 420, height: 720, themeColors: true });

function post(message: PluginToUiMessage) {
  figma.ui.postMessage(message);
}

function findImageFill(node: SceneNode): ImagePaint | null {
  if (!('fills' in node)) return null;
  const fills = node.fills;
  if (fills === figma.mixed || !Array.isArray(fills)) return null;
  const imageFill = fills.find((f): f is ImagePaint => f.type === 'IMAGE' && f.visible !== false);
  return imageFill ?? null;
}

async function sendSelectedImage() {
  for (const node of figma.currentPage.selection) {
    const fill = findImageFill(node);
    if (!fill?.imageHash) continue;
    const image = figma.getImageByHash(fill.imageHash);
    if (!image) continue;
    const bytes = await image.getBytesAsync();
    post({ type: 'selected-image', bytes, name: node.name });
    return;
  }
  post({ type: 'no-image-selected' });
}

function insertSvg(svg: string, name: string) {
  try {
    const node = figma.createNodeFromSvg(svg);
    node.name = name;
    node.x = figma.viewport.center.x - node.width / 2;
    node.y = figma.viewport.center.y - node.height / 2;
    figma.currentPage.selection = [node];
    figma.viewport.scrollAndZoomIntoView([node]);
  } catch (err) {
    post({ type: 'insert-error', message: err instanceof Error ? err.message : 'Could not insert that SVG.' });
  }
}

function insertImage(bytes: Uint8Array, name: string, width: number, height: number) {
  try {
    const image = figma.createImage(bytes);
    const rect = figma.createRectangle();
    rect.name = name;
    rect.resize(width, height);
    rect.fills = [{ type: 'IMAGE', imageHash: image.hash, scaleMode: 'FILL' }];
    rect.x = figma.viewport.center.x - width / 2;
    rect.y = figma.viewport.center.y - height / 2;
    figma.currentPage.appendChild(rect);
    figma.currentPage.selection = [rect];
    figma.viewport.scrollAndZoomIntoView([rect]);
  } catch (err) {
    post({ type: 'insert-error', message: err instanceof Error ? err.message : 'Could not insert that image.' });
  }
}

figma.ui.onmessage = (message: UiToPluginMessage) => {
  switch (message.type) {
    case 'request-selected-image':
      void sendSelectedImage();
      break;
    case 'insert-svg':
      insertSvg(message.svg, message.name);
      break;
    case 'insert-image':
      insertImage(message.bytes, message.name, message.width, message.height);
      break;
    case 'resize':
      figma.ui.resize(message.width, message.height);
      break;
  }
};

figma.on('selectionchange', () => {
  void sendSelectedImage();
});
