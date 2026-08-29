'worklet';
import { Skia, type SkPath } from '@shopify/react-native-skia';
import { BRUSHES } from './brushes';
import type { BrushId, Point } from '../types';

/**
 * Turns a stroke's recorded points into a single Skia path made of stamped
 * (unioned) dab circles, interpolating between points so fast movement
 * doesn't leave gaps. This "stamp" approach is what lets pressure vary the
 * radius smoothly along the stroke, similar to real brush engines.
 */
export function buildStampedPath(
  points: Point[],
  brushId: BrushId,
  size: number
): SkPath {
  'worklet';
  const path = Skia.Path.Make();
  if (points.length === 0) return path;

  const brush = BRUSHES[brushId];
  const step = Math.max(1, size * brush.spacing);
  const radiusFor = (pressure: number) => {
    const scale = brush.minPressureScale + (1 - brush.minPressureScale) * pressure;
    return (size / 2) * scale;
  };

  let prev = points[0];
  path.addCircle(prev.x, prev.y, radiusFor(prev.pressure));

  for (let i = 1; i < points.length; i++) {
    const curr = points[i];
    const dx = curr.x - prev.x;
    const dy = curr.y - prev.y;
    const dist = Math.sqrt(dx * dx + dy * dy);
    const dabCount = Math.max(1, Math.floor(dist / step));

    for (let d = 1; d <= dabCount; d++) {
      const t = d / dabCount;
      const x = prev.x + dx * t;
      const y = prev.y + dy * t;
      const pressure = prev.pressure + (curr.pressure - prev.pressure) * t;
      path.addCircle(x, y, radiusFor(pressure));
    }
    prev = curr;
  }

  return path;
}
