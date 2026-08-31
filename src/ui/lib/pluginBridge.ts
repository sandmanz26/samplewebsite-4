import { useEffect } from 'react';
import type { PluginToUiMessage, UiToPluginMessage } from '../../shared/messages';

export function sendToPlugin(message: UiToPluginMessage) {
  parent.postMessage({ pluginMessage: message }, '*');
}

export function usePluginMessage(handler: (message: PluginToUiMessage) => void) {
  useEffect(() => {
    const listener = (event: MessageEvent) => {
      const message = event.data?.pluginMessage as PluginToUiMessage | undefined;
      if (message) handler(message);
    };
    window.addEventListener('message', listener);
    return () => window.removeEventListener('message', listener);
  }, [handler]);
}
