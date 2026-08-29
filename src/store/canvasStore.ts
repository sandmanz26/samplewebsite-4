import { create } from 'zustand';
import type { BrushId, CanvasDocument, Stroke, ToolId } from '../types';
import { DEFAULT_BRUSH } from '../engine/brushes';

const MAX_UNDO_STACK = 100;

function makeEmptyDocument(): CanvasDocument {
  return {
    id: 'local-canvas',
    name: 'My Canvas',
    width: 0,
    height: 0,
    backgroundColor: '#FFFFFF',
    strokes: [],
    updatedAt: Date.now(),
  };
}

type CanvasState = {
  document: CanvasDocument;
  redoStack: Stroke[];
  hydrated: boolean;

  tool: ToolId;
  brushId: BrushId;
  color: string;
  size: number;
  opacity: number;
  recentColors: string[];

  setTool: (tool: ToolId) => void;
  setBrush: (brushId: BrushId) => void;
  setColor: (color: string) => void;
  setSize: (size: number) => void;
  setOpacity: (opacity: number) => void;

  commitStroke: (stroke: Stroke) => void;
  undo: () => void;
  redo: () => void;
  clearCanvas: () => void;
  setCanvasSize: (width: number, height: number) => void;
  hydrate: (document: CanvasDocument) => void;
};

export const useCanvasStore = create<CanvasState>((set, get) => ({
  document: makeEmptyDocument(),
  redoStack: [],
  hydrated: false,

  tool: 'brush',
  brushId: DEFAULT_BRUSH,
  color: '#1A1A1A',
  size: 18,
  opacity: 1,
  recentColors: ['#1A1A1A', '#FFFFFF', '#E03131', '#1971C2', '#2F9E44', '#F08C00'],

  setTool: (tool) => set({ tool }),
  setBrush: (brushId) => set({ brushId }),
  setColor: (color) =>
    set((s) => ({
      color,
      recentColors: [color, ...s.recentColors.filter((c) => c !== color)].slice(0, 8),
    })),
  setSize: (size) => set({ size: Math.max(1, Math.min(size, 400)) }),
  setOpacity: (opacity) => set({ opacity: Math.max(0.02, Math.min(opacity, 1)) }),

  commitStroke: (stroke) =>
    set((s) => ({
      document: {
        ...s.document,
        strokes: [...s.document.strokes, stroke].slice(-2000),
        updatedAt: Date.now(),
      },
      redoStack: [],
    })),

  undo: () => {
    const { document, redoStack } = get();
    if (document.strokes.length === 0) return;
    const last = document.strokes[document.strokes.length - 1];
    set({
      document: {
        ...document,
        strokes: document.strokes.slice(0, -1),
        updatedAt: Date.now(),
      },
      redoStack: [...redoStack, last].slice(-MAX_UNDO_STACK),
    });
  },

  redo: () => {
    const { document, redoStack } = get();
    if (redoStack.length === 0) return;
    const stroke = redoStack[redoStack.length - 1];
    set({
      document: {
        ...document,
        strokes: [...document.strokes, stroke],
        updatedAt: Date.now(),
      },
      redoStack: redoStack.slice(0, -1),
    });
  },

  clearCanvas: () =>
    set((s) => ({
      document: { ...s.document, strokes: [], updatedAt: Date.now() },
      redoStack: [],
    })),

  setCanvasSize: (width, height) =>
    set((s) =>
      s.document.width === width && s.document.height === height
        ? s
        : { document: { ...s.document, width, height } }
    ),

  hydrate: (document) => set({ document, hydrated: true, redoStack: [] }),
}));
