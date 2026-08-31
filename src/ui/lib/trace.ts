import ImageTracer from 'imagetracerjs';

export type TraceOptions = {
  numberofcolors: number;
  colorsampling: number;
  colorquantcycles: number;
  ltres: number;
  qtres: number;
  pathomit: number;
  rightangleenhance: boolean;
  blurradius: number;
  blurdelta: number;
  strokewidth: number;
  linefilter: boolean;
  scale: number;
  roundcoords: number;
};

export const DEFAULT_TRACE_OPTIONS: TraceOptions = {
  numberofcolors: 16,
  colorsampling: 2,
  colorquantcycles: 3,
  ltres: 1,
  qtres: 1,
  pathomit: 8,
  rightangleenhance: true,
  blurradius: 0,
  blurdelta: 20,
  strokewidth: 1,
  linefilter: false,
  scale: 1,
  roundcoords: 1,
};

export type TracePresetId =
  | 'default'
  | 'photo'
  | 'posterized'
  | 'sharpIcon'
  | 'curvyLogo'
  | 'sketch'
  | 'grayscale'
  | 'highDetail';

export const TRACE_PRESETS: { id: TracePresetId; label: string; description: string; options: Partial<TraceOptions> }[] = [
  { id: 'default', label: 'Balanced', description: 'A general-purpose starting point.', options: {} },
  {
    id: 'photo',
    label: 'Photo',
    description: 'More colors and a light blur, for photographic source images.',
    options: { numberofcolors: 32, blurradius: 3, blurdelta: 24, pathomit: 4 },
  },
  {
    id: 'posterized',
    label: 'Posterized',
    description: 'Flat, few-color poster look.',
    options: { numberofcolors: 4, colorsampling: 0, blurradius: 5 },
  },
  {
    id: 'sharpIcon',
    label: 'Sharp / Icon',
    description: 'Crisp corners, minimal smoothing — good for logos and icons.',
    options: { qtres: 0.01, ltres: 0.01, numberofcolors: 8, linefilter: false, pathomit: 2 },
  },
  {
    id: 'curvyLogo',
    label: 'Curvy',
    description: 'Rounded, flowing curves instead of sharp corners.',
    options: { ltres: 0.01, linefilter: true, rightangleenhance: false, numberofcolors: 12 },
  },
  {
    id: 'sketch',
    label: 'Sketch / Line art',
    description: 'Thin strokes, few colors — good for line drawings.',
    options: { numberofcolors: 2, colorsampling: 0, strokewidth: 1.5, pathomit: 1 },
  },
  {
    id: 'grayscale',
    label: 'Grayscale',
    description: 'Reduces to a handful of gray tones.',
    options: { colorsampling: 0, colorquantcycles: 1, numberofcolors: 7 },
  },
  {
    id: 'highDetail',
    label: 'High detail',
    description: 'Maximum fidelity — more colors and paths, larger output.',
    options: { pathomit: 0, roundcoords: 2, ltres: 0.5, qtres: 0.5, numberofcolors: 64 },
  },
];

export function traceImageDataToSVG(imageData: ImageData, options: TraceOptions): string {
  return ImageTracer.imagedataToSVG(imageData, { ...options, viewbox: true, desc: false });
}
