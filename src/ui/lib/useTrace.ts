import { useEffect, useRef, useState } from 'react';
import { traceImageDataToSVG, type TraceOptions } from './trace';

const DEBOUNCE_MS = 250;

/**
 * imagetracerjs runs synchronously and can take a second or more on large,
 * detailed images. Debouncing avoids re-tracing on every slider tick, and
 * the setTimeout(0) hop lets the browser paint the "tracing…" state before
 * the blocking work runs, since a synchronous call in the same tick would
 * never let React's "processing" render reach the screen first.
 */
export function useTrace(imageData: ImageData | null, options: TraceOptions) {
  const [svg, setSvg] = useState<string | null>(null);
  const [isProcessing, setIsProcessing] = useState(false);
  const requestId = useRef(0);

  useEffect(() => {
    if (!imageData) {
      setSvg(null);
      return;
    }

    const myRequest = ++requestId.current;
    setIsProcessing(true);

    const debounce = setTimeout(() => {
      setTimeout(() => {
        if (myRequest !== requestId.current) return;
        try {
          const result = traceImageDataToSVG(imageData, options);
          if (myRequest === requestId.current) {
            setSvg(result);
            setIsProcessing(false);
          }
        } catch (err) {
          if (myRequest === requestId.current) {
            setIsProcessing(false);
          }
          console.error('Tracing failed', err);
        }
      }, 0);
    }, DEBOUNCE_MS);

    return () => clearTimeout(debounce);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [imageData, JSON.stringify(options)]);

  return { svg, isProcessing };
}
