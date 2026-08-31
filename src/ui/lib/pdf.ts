import * as pdfjsLib from 'pdfjs-dist';
// Figma's plugin UI is a single inlined HTML string with no server behind
// it, so a normal `?url` reference to a separate worker file (what the
// standalone web app uses) has nothing to resolve against. Embedding the
// worker's source as a string and handing the browser a Blob URL for it
// keeps the worker self-contained inside the one HTML file Figma loads.
import pdfWorkerSource from 'pdfjs-dist/build/pdf.worker.mjs?raw';

const workerBlobUrl = URL.createObjectURL(new Blob([pdfWorkerSource], { type: 'text/javascript' }));
pdfjsLib.GlobalWorkerOptions.workerSrc = workerBlobUrl;

// Illustrator has saved .ai files with an embedded, standards-compliant PDF
// stream since CS days ("PDF compatibility", on by default), so pdf.js can
// open most real-world .ai files even though it has no idea about the
// Illustrator-specific data alongside it.
export async function loadDocument(file: File) {
  const buffer = await file.arrayBuffer();
  const doc = await pdfjsLib.getDocument({ data: buffer }).promise;
  return doc;
}

export async function renderPageToCanvas(
  doc: pdfjsLib.PDFDocumentProxy,
  pageNumber: number,
  targetLongEdge: number
): Promise<HTMLCanvasElement> {
  const page = await doc.getPage(pageNumber);
  const baseViewport = page.getViewport({ scale: 1 });
  const scale = targetLongEdge / Math.max(baseViewport.width, baseViewport.height);
  const viewport = page.getViewport({ scale });

  const canvas = document.createElement('canvas');
  canvas.width = Math.ceil(viewport.width);
  canvas.height = Math.ceil(viewport.height);
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas 2D context is not available in this browser.');

  // .ai/PDF canvases are transparent by default; flatten to white so
  // artwork with white linework stays visible once traced.
  ctx.fillStyle = '#FFFFFF';
  ctx.fillRect(0, 0, canvas.width, canvas.height);

  await page.render({ canvas, canvasContext: ctx, viewport }).promise;
  return canvas;
}
