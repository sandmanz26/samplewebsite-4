export function loadImageFromFile(file: File): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      URL.revokeObjectURL(url);
      resolve(img);
    };
    img.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error(`Could not decode "${file.name}" as an image.`));
    };
    img.src = url;
  });
}

const MAX_TRACE_DIMENSION = 2200;

export type DrawOptions = {
  /** Fill drawn under the image before compositing, e.g. to flatten transparency to white. */
  background?: string | null;
  /** Caps the longest edge so tracing/background-removal stay fast on huge uploads. */
  maxDimension?: number;
};

export function drawToCanvas(
  source: CanvasImageSource,
  width: number,
  height: number,
  { background = null, maxDimension = MAX_TRACE_DIMENSION }: DrawOptions = {}
): HTMLCanvasElement {
  const scale = Math.min(1, maxDimension / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(width * scale));
  canvas.height = Math.max(1, Math.round(height * scale));

  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas 2D context is not available in this browser.');

  if (background) {
    ctx.fillStyle = background;
    ctx.fillRect(0, 0, canvas.width, canvas.height);
  }
  ctx.drawImage(source, 0, 0, canvas.width, canvas.height);
  return canvas;
}

export function canvasToImageData(canvas: HTMLCanvasElement): ImageData {
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas 2D context is not available in this browser.');
  return ctx.getImageData(0, 0, canvas.width, canvas.height);
}

export function canvasToBlob(canvas: HTMLCanvasElement, type = 'image/png', quality?: number): Promise<Blob> {
  return new Promise((resolve, reject) => {
    canvas.toBlob(
      (blob) => (blob ? resolve(blob) : reject(new Error('Failed to encode canvas to an image.'))),
      type,
      quality
    );
  });
}
