import type { BrushId } from '../types';

export type BrushDefinition = {
  id: BrushId;
  name: string;
  /** Dab spacing as a fraction of brush size (smaller = smoother, slower). */
  spacing: number;
  /** Radius multiplier at zero pressure, so strokes taper instead of vanishing. */
  minPressureScale: number;
  /** Soft (blurred) edge, like an airbrush. */
  softEdge: boolean;
  /** Adds subtle per-dab size/position jitter for a hand-drawn texture. */
  textured: boolean;
  icon: string;
};

export const BRUSHES: Record<BrushId, BrushDefinition> = {
  pencil: {
    id: 'pencil',
    name: 'Pencil',
    spacing: 0.12,
    minPressureScale: 0.35,
    softEdge: false,
    textured: true,
    icon: 'pencil',
  },
  inkPen: {
    id: 'inkPen',
    name: 'Ink Pen',
    spacing: 0.08,
    minPressureScale: 0.7,
    softEdge: false,
    textured: false,
    icon: 'create',
  },
  marker: {
    id: 'marker',
    name: 'Marker',
    spacing: 0.2,
    minPressureScale: 0.9,
    softEdge: false,
    textured: false,
    icon: 'brush',
  },
  airbrush: {
    id: 'airbrush',
    name: 'Airbrush',
    spacing: 0.1,
    minPressureScale: 0.5,
    softEdge: true,
    textured: false,
    icon: 'ellipse',
  },
};

export const BRUSH_LIST: BrushDefinition[] = Object.values(BRUSHES);

export const DEFAULT_BRUSH: BrushId = 'inkPen';
