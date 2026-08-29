import type { CanvasDocument, Stroke } from '../types';

/**
 * Figma sync — design notes
 * ==========================
 * Every stroke is already stored as vector data (an ordered point list plus
 * color/size/opacity), not baked pixels, specifically so it can eventually be
 * handed to Figma instead of just exported as a flat PNG. This file is the
 * seam for that: today it only offers an SVG serializer, which is the
 * concrete first step and also the input format the rest of the sync path
 * would consume.
 *
 * Why not push to Figma directly yet: the public Figma REST API does not
 * currently accept new vector nodes (it's read/comment/variables-oriented),
 * so writing shapes into a file has to go through a Figma plugin. The
 * intended path once that's built:
 *   1. `documentToSVG()` (below) turns the current canvas into SVG paths.
 *   2. A small companion Figma plugin imports that SVG into a frame, run
 *      either manually or triggered via a relay the plugin polls.
 *   3. For live/two-way sync, the plugin would push edits back through the
 *      same relay and this app would merge them into `strokes`.
 * `pushToFigma` is the placeholder for step 2/3 wiring and intentionally
 * throws until that plugin exists — silently no-op-ing would be worse than
 * an explicit "not built yet".
 */

function strokeToSvgPath(stroke: Stroke): string {
  if (stroke.points.length === 0) return '';
  const [first, ...rest] = stroke.points;
  const d = [`M ${first.x.toFixed(2)} ${first.y.toFixed(2)}`, ...rest.map((p) => `L ${p.x.toFixed(2)} ${p.y.toFixed(2)}`)].join(' ');
  const blend = stroke.tool === 'eraser' ? 'destination-out' : 'normal';
  return `<path d="${d}" fill="none" stroke="${stroke.color}" stroke-opacity="${stroke.opacity}" stroke-width="${stroke.size}" stroke-linecap="round" stroke-linejoin="round" style="mix-blend-mode:${blend}" />`;
}

export function documentToSVG(document: CanvasDocument): string {
  const paths = document.strokes.map(strokeToSvgPath).join('\n  ');
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${document.width}" height="${document.height}" viewBox="0 0 ${document.width} ${document.height}">
  <rect width="100%" height="100%" fill="${document.backgroundColor}" />
  ${paths}
</svg>`;
}

export async function pushToFigma(_document: CanvasDocument): Promise<never> {
  throw new Error(
    'Figma sync is not wired up yet — export via documentToSVG() and import it with the companion Figma plugin once it exists.'
  );
}
