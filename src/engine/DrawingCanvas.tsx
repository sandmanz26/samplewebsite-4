import React, { useCallback, useMemo } from 'react';
import { StyleSheet, View, type LayoutChangeEvent } from 'react-native';
import {
  Canvas,
  Fill,
  Group,
  Path,
  BlurMask,
  type CanvasRef,
  type SkPath,
} from '@shopify/react-native-skia';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import Animated, {
  useSharedValue,
  useDerivedValue,
  runOnJS,
  useAnimatedStyle,
  type DerivedValue,
} from 'react-native-reanimated';
import { useCanvasStore } from '../store/canvasStore';
import { buildStampedPath } from './strokePath';
import { BRUSHES } from './brushes';
import type { Point, Stroke } from '../types';

const MIN_SCALE = 0.25;
const MAX_SCALE = 8;
const TAP_MOVE_THRESHOLD = 12;

export type DrawingCanvasHandle = { current: CanvasRef | null };

type Props = {
  canvasRef: React.RefObject<CanvasRef | null>;
};

export function DrawingCanvas({ canvasRef }: Props) {
  const document = useCanvasStore((s) => s.document);
  const tool = useCanvasStore((s) => s.tool);
  const brushId = useCanvasStore((s) => s.brushId);
  const color = useCanvasStore((s) => s.color);
  const size = useCanvasStore((s) => s.size);
  const opacity = useCanvasStore((s) => s.opacity);
  const commitStroke = useCanvasStore((s) => s.commitStroke);
  const undo = useCanvasStore((s) => s.undo);
  const redo = useCanvasStore((s) => s.redo);
  const setCanvasSize = useCanvasStore((s) => s.setCanvasSize);

  // View transform (pan/zoom of the canvas viewport). Not part of the
  // document — purely ephemeral navigation state.
  const translateX = useSharedValue(0);
  const translateY = useSharedValue(0);
  const scale = useSharedValue(1);
  const savedTranslateX = useSharedValue(0);
  const savedTranslateY = useSharedValue(0);
  const savedScale = useSharedValue(1);

  // The stroke currently being drawn, tracked on the UI thread so it can
  // render every frame without round-tripping through React state.
  const activePoints = useSharedValue<Point[]>([]);
  const activeTool = useSharedValue(tool);
  const activeBrushId = useSharedValue(brushId);
  const activeColor = useSharedValue(color);
  const activeSize = useSharedValue(size);
  const activeOpacity = useSharedValue(opacity);
  activeTool.value = tool;
  activeBrushId.value = brushId;
  activeColor.value = color;
  activeSize.value = size;
  activeOpacity.value = opacity;

  const livePath = useDerivedValue(() => {
    return buildStampedPath(activePoints.value, activeBrushId.value, activeSize.value);
  }, [activePoints, activeBrushId, activeSize]);

  const handleCommit = useCallback(
    (stroke: Stroke) => commitStroke(stroke),
    [commitStroke]
  );

  const drawGesture = useMemo(
    () =>
      Gesture.Pan()
        .minPointers(1)
        .maxPointers(1)
        .averageTouches(false)
        .onBegin((e) => {
          'worklet';
          const x = (e.x - translateX.value) / scale.value;
          const y = (e.y - translateY.value) / scale.value;
          const pressure = e.stylusData?.pressure ?? 1;
          activePoints.value = [{ x, y, pressure }];
        })
        .onUpdate((e) => {
          'worklet';
          const x = (e.x - translateX.value) / scale.value;
          const y = (e.y - translateY.value) / scale.value;
          const pressure = e.stylusData?.pressure ?? 1;
          activePoints.value = [...activePoints.value, { x, y, pressure }];
        })
        .onEnd(() => {
          'worklet';
          const points = activePoints.value;
          if (points.length > 0) {
            const stroke: Stroke = {
              id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
              tool: activeTool.value,
              brushId: activeBrushId.value,
              color: activeColor.value,
              size: activeSize.value,
              opacity: activeOpacity.value,
              points,
            };
            runOnJS(handleCommit)(stroke);
          }
          activePoints.value = [];
        })
        .onFinalize(() => {
          'worklet';
          activePoints.value = [];
        }),
    [handleCommit, translateX, translateY, scale, activePoints, activeTool, activeBrushId, activeColor, activeSize, activeOpacity]
  );

  const panTransformGesture = useMemo(
    () =>
      Gesture.Pan()
        .minPointers(2)
        .maxPointers(2)
        .onUpdate((e) => {
          'worklet';
          translateX.value = savedTranslateX.value + e.translationX;
          translateY.value = savedTranslateY.value + e.translationY;
        })
        .onEnd(() => {
          'worklet';
          savedTranslateX.value = translateX.value;
          savedTranslateY.value = translateY.value;
        }),
    [translateX, translateY, savedTranslateX, savedTranslateY]
  );

  const pinchGesture = useMemo(
    () =>
      Gesture.Pinch()
        .onUpdate((e) => {
          'worklet';
          const next = savedScale.value * e.scale;
          scale.value = Math.min(MAX_SCALE, Math.max(MIN_SCALE, next));
        })
        .onEnd(() => {
          'worklet';
          savedScale.value = scale.value;
        }),
    [scale, savedScale]
  );

  // A 3-finger tap also satisfies "at least 2 pointers", so undo defers to
  // redo (the more specific gesture) and only fires once redo fails to
  // recognize — i.e. when fewer than 3 fingers were actually involved.
  const redoTap = useMemo(
    () =>
      Gesture.Tap()
        .minPointers(3)
        .maxDistance(TAP_MOVE_THRESHOLD)
        .onEnd(() => {
          'worklet';
          runOnJS(redo)();
        }),
    [redo]
  );

  const undoTap = useMemo(
    () =>
      Gesture.Tap()
        .minPointers(2)
        .maxDistance(TAP_MOVE_THRESHOLD)
        .requireExternalGestureToFail(redoTap)
        .onEnd(() => {
          'worklet';
          runOnJS(undo)();
        }),
    [undo, redoTap]
  );

  const composedGesture = useMemo(
    () =>
      Gesture.Race(
        // Exactly one pointer draws; everything else is a 2+ finger gesture.
        drawGesture,
        // Taps get first refusal so a quick 2/3-finger tap isn't stolen by
        // the pan/pinch gestures activating on the same touch-down.
        Gesture.Exclusive(
          Gesture.Race(undoTap, redoTap),
          Gesture.Simultaneous(panTransformGesture, pinchGesture)
        )
      ),
    [drawGesture, panTransformGesture, pinchGesture, undoTap, redoTap]
  );

  const canvasStyle = useAnimatedStyle(() => ({
    transform: [
      { translateX: translateX.value },
      { translateY: translateY.value },
      { scale: scale.value },
    ],
  }));

  const onLayout = useCallback(
    (e: LayoutChangeEvent) => {
      const { width, height } = e.nativeEvent.layout;
      setCanvasSize(Math.round(width), Math.round(height));
    },
    [setCanvasSize]
  );

  const strokeElements = useMemo(
    () => document.strokes.map((stroke) => <StrokeView key={stroke.id} stroke={stroke} />),
    [document.strokes]
  );

  return (
    <View style={styles.fill} onLayout={onLayout}>
      <GestureDetector gesture={composedGesture}>
        <Animated.View style={[styles.fill, canvasStyle]}>
          <Canvas style={styles.fill} ref={canvasRef}>
            <Fill color={document.backgroundColor} />
            {strokeElements}
            <LiveStrokeView
              path={livePath}
              tool={tool}
              brushId={brushId}
              color={color}
              size={size}
              opacity={opacity}
            />
          </Canvas>
        </Animated.View>
      </GestureDetector>
    </View>
  );
}

const StrokeView = React.memo(function StrokeView({ stroke }: { stroke: Stroke }) {
  const path = useMemo(
    () => buildStampedPath(stroke.points, stroke.brushId, stroke.size),
    [stroke.points, stroke.brushId, stroke.size]
  );
  const brush = BRUSHES[stroke.brushId];

  if (stroke.tool === 'eraser') {
    return <Path path={path} color="black" blendMode="clear" />;
  }

  return (
    <Group layer opacity={stroke.opacity}>
      {brush.softEdge && <BlurMask blur={stroke.size * 0.25} style="normal" />}
      <Path path={path} color={stroke.color} />
    </Group>
  );
});

function LiveStrokeView({
  path,
  tool,
  brushId,
  color,
  size,
  opacity,
}: {
  path: DerivedValue<SkPath>;
  tool: Stroke['tool'];
  brushId: Stroke['brushId'];
  color: string;
  size: number;
  opacity: number;
}) {
  const brush = BRUSHES[brushId];

  if (tool === 'eraser') {
    return <Path path={path} color="black" blendMode="clear" />;
  }

  return (
    <Group layer opacity={opacity}>
      {brush.softEdge && <BlurMask blur={size * 0.25} style="normal" />}
      <Path path={path} color={color} />
    </Group>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
});
