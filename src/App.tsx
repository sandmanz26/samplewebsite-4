import { lazy, Suspense, useState } from 'react';

// Each tool pulls in a large, independent library (imagetracerjs,
// @imgly/background-removal + onnxruntime-web, pdf.js) — lazy-loading per
// tab keeps a visit to just one tool from downloading all three.
const PngToSvgTool = lazy(() => import('./tools/PngToSvgTool').then((m) => ({ default: m.PngToSvgTool })));
const RemoveBackgroundTool = lazy(() =>
  import('./tools/RemoveBackgroundTool').then((m) => ({ default: m.RemoveBackgroundTool }))
);
const AiToSvgTool = lazy(() => import('./tools/AiToSvgTool').then((m) => ({ default: m.AiToSvgTool })));

const TABS = [
  { id: 'png-to-svg', label: 'PNG → SVG' },
  { id: 'remove-bg', label: 'Remove Background' },
  { id: 'ai-to-svg', label: 'AI → SVG' },
] as const;

type TabId = (typeof TABS)[number]['id'];

export default function App() {
  const [tab, setTab] = useState<TabId>('png-to-svg');

  return (
    <div className="flex min-h-screen flex-col bg-neutral-950 text-neutral-100">
      <header className="border-b border-neutral-800 px-6 py-4">
        <div className="mx-auto flex max-w-7xl items-center justify-between">
          <div>
            <h1 className="text-lg font-semibold tracking-tight">VectorLab</h1>
            <p className="text-xs text-neutral-500">
              Client-side design tools — everything runs in your browser, nothing is uploaded anywhere.
            </p>
          </div>
          <nav className="flex gap-1 rounded-lg bg-neutral-900 p-1">
            {TABS.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setTab(t.id)}
                className={`rounded-md px-3 py-1.5 text-sm font-medium transition-colors ${
                  tab === t.id ? 'bg-neutral-100 text-neutral-900' : 'text-neutral-400 hover:text-neutral-200'
                }`}
              >
                {t.label}
              </button>
            ))}
          </nav>
        </div>
      </header>

      <main className="mx-auto flex w-full max-w-7xl flex-1 flex-col p-6">
        <Suspense fallback={<p className="text-sm text-neutral-500">Loading tool…</p>}>
          {tab === 'png-to-svg' && <PngToSvgTool />}
          {tab === 'remove-bg' && <RemoveBackgroundTool />}
          {tab === 'ai-to-svg' && <AiToSvgTool />}
        </Suspense>
      </main>
    </div>
  );
}
