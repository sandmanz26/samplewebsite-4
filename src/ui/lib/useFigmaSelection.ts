import { useCallback, useState } from 'react';
import { sendToPlugin, usePluginMessage } from './pluginBridge';

/**
 * Bridges a Figma canvas selection into the same `File` shape the rest of
 * the UI already works with (from <input type=file>), so both entry points
 * (upload vs. "Use selection") share one code path from there on.
 */
export function useFigmaSelection(onFile: (file: File) => void) {
  const [status, setStatus] = useState<'idle' | 'waiting' | 'none'>('idle');

  usePluginMessage(
    useCallback(
      (message) => {
        if (message.type === 'selected-image') {
          setStatus('idle');
          onFile(new File([new Uint8Array(message.bytes)], message.name || 'selection.png', { type: 'image/png' }));
        } else if (message.type === 'no-image-selected') {
          setStatus('none');
        }
      },
      [onFile]
    )
  );

  const requestSelection = () => {
    setStatus('waiting');
    sendToPlugin({ type: 'request-selected-image' });
  };

  return { requestSelection, status };
}
