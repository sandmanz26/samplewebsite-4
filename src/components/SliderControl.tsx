import React, { useMemo, useState } from 'react';
import { View, StyleSheet, Text } from 'react-native';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import { runOnJS } from 'react-native-reanimated';

type Props = {
  label: string;
  value: number;
  min: number;
  max: number;
  onChange: (value: number) => void;
  formatValue?: (value: number) => string;
};

const TRACK_HEIGHT = 140;
const THUMB_SIZE = 26;

export function SliderControl({ label, value, min, max, onChange, formatValue }: Props) {
  const [trackHeight, setTrackHeight] = useState(TRACK_HEIGHT);
  const ratio = (value - min) / (max - min);

  const applyFromY = (y: number, height: number) => {
    const clampedY = Math.min(height, Math.max(0, y));
    const nextRatio = 1 - clampedY / height;
    onChange(min + nextRatio * (max - min));
  };

  const gesture = useMemo(
    () =>
      Gesture.Pan()
        .onBegin((e) => runOnJS(applyFromY)(e.y, trackHeight))
        .onUpdate((e) => runOnJS(applyFromY)(e.y, trackHeight)),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [trackHeight, min, max]
  );

  return (
    <View style={styles.container}>
      <Text style={styles.value}>{formatValue ? formatValue(value) : Math.round(value)}</Text>
      <GestureDetector gesture={gesture}>
        <View
          style={styles.track}
          onLayout={(e) => setTrackHeight(e.nativeEvent.layout.height)}
        >
          <View style={[styles.fillTrack, { height: `${ratio * 100}%` }]} />
          <View style={[styles.thumb, { bottom: `${ratio * 100}%` }]} />
        </View>
      </GestureDetector>
      <Text style={styles.label}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { alignItems: 'center', width: 56 },
  value: { fontSize: 11, color: '#666', marginBottom: 4 },
  track: {
    width: 10,
    height: TRACK_HEIGHT,
    borderRadius: 5,
    backgroundColor: '#0000000F',
    overflow: 'visible',
    justifyContent: 'flex-end',
  },
  fillTrack: {
    position: 'absolute',
    bottom: 0,
    left: 0,
    right: 0,
    borderRadius: 5,
    backgroundColor: '#1A1A1A',
  },
  thumb: {
    position: 'absolute',
    left: -(THUMB_SIZE - 10) / 2,
    width: THUMB_SIZE,
    height: THUMB_SIZE,
    borderRadius: THUMB_SIZE / 2,
    marginBottom: -THUMB_SIZE / 2,
    backgroundColor: '#FFFFFF',
    borderWidth: 2,
    borderColor: '#1A1A1A',
  },
  label: { fontSize: 11, color: '#666', marginTop: 4 },
});
