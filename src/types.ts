export type Point = {
  x: number;
  y: number;
  /** 0-1. Real stylus pressure when available, otherwise a constant 1. */
  pressure: number;
};

export type ToolId = 'brush' | 'eraser';

export type BrushId = 'pencil' | 'inkPen' | 'marker' | 'airbrush';

export type Stroke = {
  id: string;
  tool: ToolId;
  brushId: BrushId;
  /** Hex color, e.g. #RRGGBB. Alpha is handled separately via `opacity`. */
  color: string;
  /** Base diameter in canvas points. */
  size: number;
  /** 0-1 stroke opacity, applied once per stroke (dabs don't stack alpha). */
  opacity: number;
  points: Point[];
};

export type CanvasDocument = {
  id: string;
  name: string;
  width: number;
  height: number;
  backgroundColor: string;
  strokes: Stroke[];
  updatedAt: number;
};
