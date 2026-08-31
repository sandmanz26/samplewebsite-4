import { useState } from 'react';
import { removeBackground, type Config } from '@imgly/background-removal';
import { Dropzone } from '../components/Dropzone';
import { downloadBlob, baseName, formatBytes } from '../lib/download';
import { useFigmaSelection } from '../lib/useFigmaSelection';
import { sendToPlugin } from '../lib/pluginBridge';

type Quality = 'fast' | 'balanced' | 'high';

const MODEL_BY_QUALITY: Record<Quality, Config['model']> = {
  fast: 'isnet_quint8',
  balanced: 'isnet_fp16',
  high: 'isnet',
};

const QUALITY_OPTIONS: { id: Quality; label: string; hint: string }[] = [
  { id: 'fast', label: 'Fast', hint: '~40 MB model, quantized' },
  { id: 'balanced', label: 'Balanced', hint: '~80 MB model (default)' },
  { id: 'high', label: 'High quality', hint: 'Largest model, slowest' },
];

const MATTE_COLORS = ['transparent', '#FFFFFF', '#000000', '#22C55E', '#3B82F6'] as const;

async function compositeOverMatte(blob: Blob, matte: string): Promise<Blob> {
  if (matte === 'transparent') return blob;
  const img = await createImageBitmap(blob);
  const canvas = document.createElement('canvas');
  canvas.width = img.width;
  canvas.height = img.height;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = matte;
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.drawImage(img, 0, 0);
  return new Promise((resolve, reject) =>
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('Failed to composite image.'))), 'image/png')
  );
}

export function RemoveBackgroundPanel() {
  const [file, setFile] = useState<File | null>(null);
  const [originalUrl, setOriginalUrl] = useState<string | null>(null);
  const [resultBlob, setResultBlob] = useState<Blob | null>(null);
  const [resultUrl, setResultUrl] = useState<string | null>(null);
  const [quality, setQuality] = useState<Quality>('balanced');
  const [matte, setMatte] = useState<(typeof MATTE_COLORS)[number]>('transparent');
  const [status, setStatus] = useState<'idle' | 'downloading-model' | 'processing' | 'done' | 'error'>('idle');
  const [progress, setProgress] = useState(0);
  const [error, setError] = useState<string | null>(null);

  const run = async (f: File, q: Quality) => {
    setError(null);
    setStatus('downloading-model');
    setProgress(0);
    setResultBlob(null);
    setResultUrl(null);
    try {
      const blob = await removeBackground(f, {
        model: MODEL_BY_QUALITY[q],
        progress: (key, current, total) => {
          setStatus(key.startsWith('fetch') ? 'downloading-model' : 'processing');
          setProgress(total > 0 ? current / total : 0);
        },
      });
      setResultBlob(blob);
      setResultUrl(URL.createObjectURL(blob));
      setStatus('done');
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : 'Background removal failed. Your browser may not support WebAssembly SIMD.'
      );
      setStatus('error');
    }
  };

  const onFile = (f: File) => {
    setFile(f);
    setOriginalUrl(URL.createObjectURL(f));
    void run(f, quality);
  };

  const { requestSelection, status: selectionStatus } = useFigmaSelection(onFile);

  const changeQuality = (q: Quality) => {
    setQuality(q);
    if (file) void run(file, q);
  };

  const download = async () => {
    if (!resultBlob || !file) return;
    const composited = await compositeOverMatte(resultBlob, matte);
    downloadBlob(`${baseName(file.name)}-cutout.png`, composited);
  };

  const insert = async () => {
    if (!resultBlob || !file) return;
    const composited = await compositeOverMatte(resultBlob, matte);
    const bitmap = await createImageBitmap(composited);
    const bytes = new Uint8Array(await composited.arrayBuffer());
    sendToPlugin({
      type: 'insert-image',
      bytes,
      name: `${baseName(file.name)}-cutout`,
      width: bitmap.width,
      height: bitmap.height,
    });
  };

  return (
    <div className="space-y-5">
      {!file ? (
        <>
          <button
            type="button"
            onClick={requestSelection}
            className="w-full rounded-lg border border-neutral-700 py-2 text-sm text-neutral-200 transition-colors hover:border-neutral-500"
          >
            Use selected layer
          </button>
          {selectionStatus === 'none' && (
            <p className="text-xs text-amber-400">
              Select a layer with an image fill on the canvas first, or drop a file below.
            </p>
          )}
          <Dropzone accept="image/png,image/jpeg,image/webp" hint="PNG, JPG, or WebP" onFile={onFile} />
        </>
      ) : (
        <>
          <button
            type="button"
            onClick={() => {
              setFile(null);
              setOriginalUrl(null);
              setResultBlob(null);
              setResultUrl(null);
              setStatus('idle');
            }}
            className="text-sm text-neutral-500 hover:text-neutral-300"
          >
            ← Choose a different image
          </button>

          <div className="grid grid-cols-2 gap-2">
            <div className="checkerboard flex h-28 items-center justify-center overflow-hidden rounded-xl">
              {originalUrl && <img src={originalUrl} alt="Original" className="max-h-full max-w-full object-contain" />}
            </div>
            <div
              className="flex h-28 items-center justify-center overflow-hidden rounded-xl"
              style={matte === 'transparent' ? undefined : { background: matte }}
            >
              <div className={matte === 'transparent' ? 'checkerboard flex h-full w-full items-center justify-center' : 'flex h-full w-full items-center justify-center'}>
                {resultUrl ? (
                  <img src={resultUrl} alt="Background removed" className="max-h-full max-w-full object-contain" />
                ) : (
                  <p className="px-2 text-center text-xs text-neutral-500">
                    {status === 'downloading-model' || status === 'processing' ? 'Working…' : 'Result'}
                  </p>
                )}
              </div>
            </div>
          </div>

          <div>
            <div className="mb-2 text-sm text-neutral-300">Model quality</div>
            <div className="space-y-1.5">
              {QUALITY_OPTIONS.map((q) => (
                <button
                  key={q.id}
                  type="button"
                  onClick={() => changeQuality(q.id)}
                  className={`block w-full rounded-lg border px-3 py-2 text-left text-sm transition-colors ${
                    quality === q.id
                      ? 'border-emerald-400 bg-emerald-400/10 text-emerald-300'
                      : 'border-neutral-700 text-neutral-400 hover:border-neutral-500'
                  }`}
                >
                  {q.label}
                  <span className="ml-2 text-xs text-neutral-500">{q.hint}</span>
                </button>
              ))}
            </div>
          </div>

          <div>
            <div className="mb-2 text-sm text-neutral-300">Background</div>
            <div className="flex gap-2">
              {MATTE_COLORS.map((c) => (
                <button
                  key={c}
                  type="button"
                  onClick={() => setMatte(c)}
                  title={c === 'transparent' ? 'Transparent' : c}
                  className={`checkerboard h-8 w-8 rounded-full border-2 ${
                    matte === c ? 'border-emerald-400' : 'border-neutral-700'
                  }`}
                  style={c === 'transparent' ? undefined : { background: c }}
                />
              ))}
            </div>
          </div>

          {(status === 'downloading-model' || status === 'processing') && (
            <div>
              <div className="mb-1 text-xs text-neutral-400">
                {status === 'downloading-model' ? 'Downloading model (first run only)…' : 'Removing background…'}
              </div>
              <div className="h-1.5 w-full overflow-hidden rounded-full bg-neutral-800">
                <div
                  className="h-full bg-emerald-400 transition-all"
                  style={{ width: `${Math.round(progress * 100)}%` }}
                />
              </div>
            </div>
          )}

          <div className="text-xs text-neutral-500">{resultBlob && `PNG: ${formatBytes(resultBlob.size)}`}</div>

          <button
            type="button"
            disabled={!resultBlob}
            onClick={insert}
            className="w-full rounded-lg bg-emerald-500 py-2 text-sm font-medium text-black transition-colors hover:bg-emerald-400 disabled:opacity-40"
          >
            Insert into Figma
          </button>
          <button
            type="button"
            disabled={!resultBlob}
            onClick={download}
            className="w-full rounded-lg border border-neutral-700 py-1.5 text-sm text-neutral-300 transition-colors hover:border-neutral-500 disabled:opacity-40"
          >
            Download PNG
          </button>
        </>
      )}
      {error && <p className="text-sm text-red-400">{error}</p>}
      <p className="border-t border-neutral-800 pt-3 text-xs leading-relaxed text-neutral-500">
        Runs fully on-device via WebAssembly. The neural network is fetched from IMG.LY's CDN the first time
        and cached after that.
      </p>
    </div>
  );
}
