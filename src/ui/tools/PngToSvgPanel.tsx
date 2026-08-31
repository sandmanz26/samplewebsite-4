import { useMemo, useState } from 'react';
import { Dropzone } from '../components/Dropzone';
import { TraceControls } from '../components/TraceControls';
import { SvgOutputPanel } from '../components/SvgOutputPanel';
import { Toggle } from '../components/Toggle';
import { loadImageFromFile, drawToCanvas, canvasToImageData } from '../lib/canvas';
import { useTrace } from '../lib/useTrace';
import { useFigmaSelection } from '../lib/useFigmaSelection';
import { sendToPlugin } from '../lib/pluginBridge';
import { DEFAULT_TRACE_OPTIONS, type TraceOptions, type TracePresetId } from '../lib/trace';
import { baseName } from '../lib/download';

export function PngToSvgPanel() {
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

  const { requestSelection, status: selectionStatus } = useFigmaSelection(onFile);

  const onFlattenChange = async (v: boolean) => {
    setFlattenWhite(v);
    if (file) await rebuildImageData(file, v);
  };

  const { svg, isProcessing } = useTrace(imageData, options);
  const outFilename = useMemo(() => (file ? `${baseName(file.name)}.svg` : 'image.svg'), [file]);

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
          <div className="flex items-center gap-3">
            {previewUrl && (
              <img src={previewUrl} alt="Source" className="h-10 w-10 rounded object-cover" />
            )}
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
          </div>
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
          <SvgOutputPanel
            svg={svg}
            isProcessing={isProcessing}
            filename={outFilename}
            originalBytes={file?.size}
            onInsert={(svgOut) => sendToPlugin({ type: 'insert-svg', svg: svgOut, name: baseName(outFilename) })}
          />
        </>
      )}
      {error && <p className="text-sm text-red-400">{error}</p>}
    </div>
  );
}
