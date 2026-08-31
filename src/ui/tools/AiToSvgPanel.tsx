import { useEffect, useMemo, useState } from 'react';
import type { PDFDocumentProxy } from 'pdfjs-dist';
import { Dropzone } from '../components/Dropzone';
import { TraceControls } from '../components/TraceControls';
import { SvgOutputPanel } from '../components/SvgOutputPanel';
import { Slider } from '../components/Slider';
import { loadDocument, renderPageToCanvas } from '../lib/pdf';
import { canvasToImageData } from '../lib/canvas';
import { useTrace } from '../lib/useTrace';
import { sendToPlugin } from '../lib/pluginBridge';
import { DEFAULT_TRACE_OPTIONS, type TraceOptions, type TracePresetId } from '../lib/trace';
import { baseName } from '../lib/download';

export function AiToSvgPanel() {
  const [file, setFile] = useState<File | null>(null);
  const [doc, setDoc] = useState<PDFDocumentProxy | null>(null);
  const [pageNumber, setPageNumber] = useState(1);
  const [renderSize, setRenderSize] = useState(1600);
  const [previewCanvas, setPreviewCanvas] = useState<HTMLCanvasElement | null>(null);
  const [imageData, setImageData] = useState<ImageData | null>(null);
  const [options, setOptions] = useState<TraceOptions>(DEFAULT_TRACE_OPTIONS);
  const [preset, setPreset] = useState<TracePresetId>('sharpIcon');
  const [error, setError] = useState<string | null>(null);
  const [isLoadingPage, setIsLoadingPage] = useState(false);

  const onFile = async (f: File) => {
    setError(null);
    setFile(f);
    setDoc(null);
    setImageData(null);
    setPreviewCanvas(null);
    try {
      const loaded = await loadDocument(f);
      setDoc(loaded);
      setPageNumber(1);
    } catch {
      setError(
        'Could not open that file. Only .ai files saved with "PDF compatibility" (the Illustrator default) and plain .pdf files are supported.'
      );
    }
  };

  useEffect(() => {
    if (!doc) return;
    let cancelled = false;
    setIsLoadingPage(true);
    renderPageToCanvas(doc, pageNumber, renderSize)
      .then((canvas) => {
        if (cancelled) return;
        setPreviewCanvas(canvas);
        setImageData(canvasToImageData(canvas));
      })
      .catch(() => {
        if (!cancelled) setError('Could not render that page.');
      })
      .finally(() => {
        if (!cancelled) setIsLoadingPage(false);
      });
    return () => {
      cancelled = true;
    };
  }, [doc, pageNumber, renderSize]);

  const { svg, isProcessing } = useTrace(imageData, options);
  const outFilename = useMemo(() => (file ? `${baseName(file.name)}.svg` : 'artwork.svg'), [file]);

  return (
    <div className="space-y-5">
      {!file ? (
        <Dropzone accept=".ai,.pdf,application/pdf,application/postscript" hint="Illustrator (.ai) or .pdf" onFile={onFile} />
      ) : (
        <>
          <button
            type="button"
            onClick={() => {
              setFile(null);
              setDoc(null);
              setImageData(null);
              setPreviewCanvas(null);
            }}
            className="text-sm text-neutral-500 hover:text-neutral-300"
          >
            ← Choose a different file
          </button>

          {doc && doc.numPages > 1 && (
            <div className="flex items-center justify-between text-sm text-neutral-300">
              <span>Artboard / page</span>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  disabled={pageNumber <= 1}
                  onClick={() => setPageNumber((n) => n - 1)}
                  className="rounded border border-neutral-700 px-2 disabled:opacity-30"
                >
                  ‹
                </button>
                <span className="tabular-nums">
                  {pageNumber} / {doc.numPages}
                </span>
                <button
                  type="button"
                  disabled={pageNumber >= doc.numPages}
                  onClick={() => setPageNumber((n) => n + 1)}
                  className="rounded border border-neutral-700 px-2 disabled:opacity-30"
                >
                  ›
                </button>
              </div>
            </div>
          )}

          <div className="checkerboard flex h-40 items-center justify-center overflow-hidden rounded-xl">
            {previewCanvas ? (
              <img
                src={previewCanvas.toDataURL()}
                alt="Rendered artwork"
                className="max-h-full max-w-full object-contain"
              />
            ) : (
              <p className="text-sm text-neutral-500">{isLoadingPage ? 'Rendering…' : 'Artwork preview'}</p>
            )}
          </div>

          <Slider
            label="Render resolution"
            value={renderSize}
            min={600}
            max={3000}
            step={100}
            formatValue={(v) => `${v}px`}
            onChange={setRenderSize}
          />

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
      <p className="border-t border-neutral-800 pt-3 text-xs leading-relaxed text-neutral-500">
        This traces the artwork's rendered appearance rather than extracting Illustrator's original vector
        paths — Illustrator's native format can't be parsed outside Illustrator. For pixel-perfect path reuse,
        export as SVG from Illustrator directly; use this when you only have the .ai file.
      </p>
    </div>
  );
}
