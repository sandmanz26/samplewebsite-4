import { useState } from 'react';
import { PngToSvgPanel } from './ui/tools/PngToSvgPanel';
import { RemoveBackgroundPanel } from './ui/tools/RemoveBackgroundPanel';
import { AiToSvgPanel } from './ui/tools/AiToSvgPanel';

const TABS = [
  { id: 'png-to-svg', label: 'PNG → SVG' },
  { id: 'remove-bg', label: 'Remove BG' },
  { id: 'ai-to-svg', label: 'AI → SVG' },
] as const;

type TabId = (typeof TABS)[number]['id'];

export default function App() {
  const [tab, setTab] = useState<TabId>('png-to-svg');

  return (
    <div className="flex min-h-screen flex-col bg-neutral-950 text-neutral-100">
      <nav className="flex gap-1 border-b border-neutral-800 p-2">
        {TABS.map((t) => (
          <button
            key={t.id}
            type="button"
            onClick={() => setTab(t.id)}
            className={`flex-1 rounded-md px-2 py-1.5 text-xs font-medium transition-colors ${
              tab === t.id ? 'bg-neutral-100 text-neutral-900' : 'text-neutral-400 hover:text-neutral-200'
            }`}
          >
            {t.label}
          </button>
        ))}
      </nav>

      <main className="flex-1 p-4">
        {tab === 'png-to-svg' && <PngToSvgPanel />}
        {tab === 'remove-bg' && <RemoveBackgroundPanel />}
        {tab === 'ai-to-svg' && <AiToSvgPanel />}
      </main>
    </div>
  );
}
