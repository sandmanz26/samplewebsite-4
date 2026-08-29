import React, { useMemo, useState } from 'react';
import { View, StyleSheet, Pressable, TextInput } from 'react-native';
import { Canvas, Rect, RoundedRect, Group, LinearGradient, vec, Circle } from '@shopify/react-native-skia';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import { useSharedValue, useDerivedValue, useAnimatedReaction, runOnJS } from 'react-native-reanimated';
import { useCanvasStore } from '../store/canvasStore';
import { hexToHsv, hsvToHex, HUE_SPECTRUM, type HSV } from '../utils/color';

const SV_SIZE = 220;
const HUE_HEIGHT = 28;

function clamp(v: number, min: number, max: number) {
  'worklet';
  return Math.min(max, Math.max(min, v));
}

export function ColorPicker() {
  const color = useCanvasStore((s) => s.color);
  const setColor = useCanvasStore((s) => s.setColor);
  const recentColors = useCanvasStore((s) => s.recentColors);

  const [hexInput, setHexInput] = useState(color);
  // Driving the picker off a shared value (instead of React state) means the
  // pan gestures below can update it directly on the UI thread every frame;
  // this reaction is the only point where that syncs back to JS/Zustand.
  const hsv = useSharedValue<HSV>(hexToHsv(color));

  useAnimatedReaction(
    () => hsv.value,
    (curr, prev) => {
      if (prev && curr.h === prev.h && curr.s === prev.s && curr.v === prev.v) return;
      const hex = hsvToHex(curr);
      runOnJS(setColor)(hex);
      runOnJS(setHexInput)(hex);
    }
  );

  const svGesture = useMemo(
    () =>
      Gesture.Pan()
        .onBegin((e) => {
          'worklet';
          hsv.value = {
            h: hsv.value.h,
            s: clamp(e.x / SV_SIZE, 0, 1),
            v: clamp(1 - e.y / SV_SIZE, 0, 1),
          };
        })
        .onUpdate((e) => {
          'worklet';
          hsv.value = {
            h: hsv.value.h,
            s: clamp(e.x / SV_SIZE, 0, 1),
            v: clamp(1 - e.y / SV_SIZE, 0, 1),
          };
        }),
    [hsv]
  );

  const hueGesture = useMemo(
    () =>
      Gesture.Pan()
        .onBegin((e) => {
          'worklet';
          hsv.value = { ...hsv.value, h: clamp((e.x / SV_SIZE) * 360, 0, 359.999) };
        })
        .onUpdate((e) => {
          'worklet';
          hsv.value = { ...hsv.value, h: clamp((e.x / SV_SIZE) * 360, 0, 359.999) };
        }),
    [hsv]
  );

  const hueColor = useDerivedValue(() => hsvToHex({ h: hsv.value.h, s: 1, v: 1 }), [hsv]);
  const cursorX = useDerivedValue(() => hsv.value.s * SV_SIZE, [hsv]);
  const cursorY = useDerivedValue(() => (1 - hsv.value.v) * SV_SIZE, [hsv]);
  const hueX = useDerivedValue(() => (hsv.value.h / 360) * SV_SIZE, [hsv]);

  const commitHex = () => {
    const clean = /^#?[0-9a-fA-F]{6}$/.test(hexInput) ? hexInput.replace('#', '') : null;
    if (!clean) {
      setHexInput(color);
      return;
    }
    const hex = `#${clean.toUpperCase()}`;
    hsv.value = hexToHsv(hex);
    setColor(hex);
    setHexInput(hex);
  };

  const pickSwatch = (c: string) => {
    hsv.value = hexToHsv(c);
    setHexInput(c);
    setColor(c);
  };

  return (
    <View style={styles.container}>
      <GestureDetector gesture={svGesture}>
        <View style={styles.svWrapper}>
          <Canvas style={{ width: SV_SIZE, height: SV_SIZE }}>
            <Rect x={0} y={0} width={SV_SIZE} height={SV_SIZE} color={hueColor} />
            <Rect x={0} y={0} width={SV_SIZE} height={SV_SIZE}>
              <LinearGradient
                start={vec(0, 0)}
                end={vec(SV_SIZE, 0)}
                colors={['#FFFFFF', '#FFFFFF00']}
              />
            </Rect>
            <Group blendMode="multiply">
              <Rect x={0} y={0} width={SV_SIZE} height={SV_SIZE}>
                <LinearGradient
                  start={vec(0, 0)}
                  end={vec(0, SV_SIZE)}
                  colors={['#FFFFFF', '#000000']}
                />
              </Rect>
            </Group>
            <Circle cx={cursorX} cy={cursorY} r={9} color="white" style="stroke" strokeWidth={2.5} />
            <Circle cx={cursorX} cy={cursorY} r={9} color="black" style="stroke" strokeWidth={1} opacity={0.4} />
          </Canvas>
        </View>
      </GestureDetector>

      <GestureDetector gesture={hueGesture}>
        <View style={styles.hueWrapper}>
          <Canvas style={{ width: SV_SIZE, height: HUE_HEIGHT }}>
            <RoundedRect x={0} y={0} width={SV_SIZE} height={HUE_HEIGHT} r={6}>
              <LinearGradient start={vec(0, 0)} end={vec(SV_SIZE, 0)} colors={HUE_SPECTRUM} />
            </RoundedRect>
            <Circle cx={hueX} cy={HUE_HEIGHT / 2} r={HUE_HEIGHT / 2 - 2} color="white" style="stroke" strokeWidth={3} />
          </Canvas>
        </View>
      </GestureDetector>

      <View style={styles.row}>
        <View style={[styles.swatchPreview, { backgroundColor: color }]} />
        <TextInput
          value={hexInput}
          onChangeText={setHexInput}
          onEndEditing={commitHex}
          autoCapitalize="characters"
          maxLength={7}
          style={styles.hexInput}
          placeholder="#000000"
          placeholderTextColor="#888"
        />
      </View>

      <View style={styles.recentRow}>
        {recentColors.map((c) => (
          <Pressable
            key={c}
            onPress={() => pickSwatch(c)}
            style={[styles.swatch, { backgroundColor: c }, c === color && styles.swatchActive]}
          />
        ))}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { padding: 16, alignItems: 'center', gap: 12 },
  svWrapper: { borderRadius: 12, overflow: 'hidden' },
  hueWrapper: { borderRadius: 6, overflow: 'hidden' },
  row: { flexDirection: 'row', alignItems: 'center', gap: 10, alignSelf: 'stretch' },
  swatchPreview: { width: 36, height: 36, borderRadius: 18, borderWidth: 1, borderColor: '#0002' },
  hexInput: {
    flex: 1,
    borderWidth: 1,
    borderColor: '#0002',
    borderRadius: 8,
    paddingHorizontal: 10,
    paddingVertical: 6,
    fontSize: 15,
    letterSpacing: 1,
  },
  recentRow: { flexDirection: 'row', flexWrap: 'wrap', gap: 8, alignSelf: 'stretch' },
  swatch: { width: 28, height: 28, borderRadius: 14, borderWidth: 1, borderColor: '#0002' },
  swatchActive: { borderWidth: 2, borderColor: '#333' },
});
