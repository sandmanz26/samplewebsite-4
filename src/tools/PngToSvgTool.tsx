import { useMemo, useState } from 'react';
import { Dropzone } from '../components/Dropzone';
import { TraceControls } from '../components/TraceControls';
import { SvgOutputPanel } from '../components/SvgOutputPanel';
import { Toggle } from '../components/Toggle';
import { loadImageFromFile, drawToCanvas, canvasToImageData } from '../lib/canvas';
import { useTrace } from '../lib/useTrace';
import { DEFAULT_TRACE_OPTIONS, type TraceOptions, type TracePresetId } from '../lib/trace';
import { baseName } from '../lib/download';

export function PngToSvgTool() {
  const [file, setFile] = useState<File | null>(null);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [imageData, setImageData] = useState<ImageData | null>(null);
  const [flattenWhite, setFlattenWhite] = useState(false);
  const [options, setOptions] = useState<TraceOptions>(DEFAULT_TRACE_OPTIONS);
  const [preset, setPreset] = useState<TracePresetId>('default');
  const [error, setError] = useState<string | null>(null);

  const rebuildImageData = async (f: File, flatten: boolean) => {
    try {
      const img = await loadImageFromFile(f);
      const canvas = drawToCanvas(img, img.naturalWidth, img.naturalHeight, {
        background: flatten ? '#FFFFFF' : null,
      });
      setImageData(canvasToImageData(canvas));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not read that image.');
      setImageData(null);
    }
  };

  const onFile = async (f: File) => {
    setFile(f);
    setPreviewUrl(URL.createObjectURL(f));
    await rebuildImageData(f, flattenWhite);
  };

  const onFlattenChange = async (v: boolean) => {
    setFlattenWhite(v);
    if (file) await rebuildImageData(file, v);
  };

  const { svg, isProcessing } = useTrace(imageData, options);
  const outFilename = useMemo(() => (file ? `${baseName(file.name)}.svg` : 'image.svg'), [file]);

  return (
    <div className="grid flex-1 grid-cols-1 gap-6 lg:grid-cols-[280px_1fr_1fr]">
      <aside className="space-y-5">
        {!file ? (
          <Dropzone accept="image/png,image/jpeg,image/webp" hint="PNG, JPG, or WebP" onFile={onFile} />
        ) : (
          <>
            <button
              type="button"
              onClick={() => {
                setFile(null);
                setPreviewUrl(null);
                setImageData(null);
              }}
              className="text-sm text-neutral-500 hover:text-neutral-300"
            >
              ← Choose a different image
            </button>
            <Toggle label="Flatten transparency to white" checked={flattenWhite} onChange={onFlattenChange} />
            <TraceControls
              options={options}
              onChange={setOptions}
              preset={preset}
              onPresetChange={(p, o) => {
                setPreset(p);
                setOptions(o);
              }}
            />
          </>
        )}
        {error && <p className="text-sm text-red-400">{error}</p>}
      </aside>

      <div className="checkerboard flex h-[60vh] items-center justify-center overflow-hidden rounded-xl">
        {previewUrl ? (
          <img src={previewUrl} alt="Original upload" className="max-h-full max-w-full object-contain" />
        ) : (
          <p className="text-sm text-neutral-500">Original image</p>
        )}
      </div>

      <SvgOutputPanel svg={svg} isProcessing={isProcessing} filename={outFilename} originalBytes={file?.size} />
    </div>
  );
}
