import { TRACE_PRESETS, DEFAULT_TRACE_OPTIONS, type TraceOptions, type TracePresetId } from '../lib/trace';
import { Slider } from './Slider';
import { Toggle } from './Toggle';

type Props = {
  options: TraceOptions;
  onChange: (options: TraceOptions) => void;
  preset: TracePresetId;
  onPresetChange: (preset: TracePresetId, options: TraceOptions) => void;
};

export function TraceControls({ options, onChange, preset, onPresetChange }: Props) {
  const set = <K extends keyof TraceOptions>(key: K, value: TraceOptions[K]) =>
    onChange({ ...options, [key]: value });

  return (
    <div className="space-y-5">
      <div>
        <div className="mb-2 text-sm text-neutral-300">Style preset</div>
        <div className="grid grid-cols-2 gap-1.5">
          {TRACE_PRESETS.map((p) => (
            <button
              key={p.id}
              type="button"
              title={p.description}
              onClick={() => onPresetChange(p.id, { ...DEFAULT_TRACE_OPTIONS, ...p.options })}
              className={`rounded-lg border px-2 py-1.5 text-left text-xs transition-colors ${
                preset === p.id
                  ? 'border-emerald-400 bg-emerald-400/10 text-emerald-300'
                  : 'border-neutral-700 text-neutral-400 hover:border-neutral-500'
              }`}
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>

      <div className="space-y-3 border-t border-neutral-800 pt-4">
        <Slider label="Colors" value={options.numberofcolors} min={2} max={64} onChange={(v) => set('numberofcolors', v)} />
        <Slider
          label="Line precision"
          value={options.ltres}
          min={0.01}
          max={5}
          step={0.01}
          formatValue={(v) => v.toFixed(2)}
          onChange={(v) => set('ltres', v)}
        />
        <Slider
          label="Curve precision"
          value={options.qtres}
          min={0.01}
          max={5}
          step={0.01}
          formatValue={(v) => v.toFixed(2)}
          onChange={(v) => set('qtres', v)}
        />
        <Slider
          label="Despeckle (remove small shapes)"
          value={options.pathomit}
          min={0}
          max={40}
          onChange={(v) => set('pathomit', v)}
        />
        <Slider
          label="Pre-blur"
          value={options.blurradius}
          min={0}
          max={10}
          onChange={(v) => set('blurradius', v)}
        />
        <Slider
          label="Stroke width"
          value={options.strokewidth}
          min={0}
          max={6}
          step={0.5}
          onChange={(v) => set('strokewidth', v)}
        />
        <Slider
          label="Output scale"
          value={options.scale}
          min={0.5}
          max={4}
          step={0.5}
          formatValue={(v) => `${v}x`}
          onChange={(v) => set('scale', v)}
        />
      </div>

      <div className="space-y-1 border-t border-neutral-800 pt-4">
        <Toggle label="Right-angle corners" checked={options.rightangleenhance} onChange={(v) => set('rightangleenhance', v)} />
        <Toggle label="Smooth curves (line filter)" checked={options.linefilter} onChange={(v) => set('linefilter', v)} />
      </div>
    </div>
  );
}
