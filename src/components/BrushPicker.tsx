import React from 'react';
import { View, Text, Pressable, StyleSheet } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { BRUSH_LIST } from '../engine/brushes';
import { useCanvasStore } from '../store/canvasStore';

export function BrushPicker() {
  const brushId = useCanvasStore((s) => s.brushId);
  const setBrush = useCanvasStore((s) => s.setBrush);

  return (
    <View style={styles.container}>
      {BRUSH_LIST.map((brush) => {
        const active = brush.id === brushId;
        return (
          <Pressable
            key={brush.id}
            onPress={() => setBrush(brush.id)}
            style={[styles.row, active && styles.rowActive]}
          >
            <Ionicons name={brush.icon as any} size={22} color={active ? '#1A1A1A' : '#666'} />
            <Text style={[styles.label, active && styles.labelActive]}>{brush.name}</Text>
            {active && <Ionicons name="checkmark" size={18} color="#1A1A1A" style={styles.check} />}
          </Pressable>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  container: { padding: 12, gap: 4 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    paddingVertical: 12,
    paddingHorizontal: 12,
    borderRadius: 10,
  },
  rowActive: { backgroundColor: '#0000000A' },
  label: { fontSize: 15, color: '#666', flex: 1 },
  labelActive: { color: '#1A1A1A', fontWeight: '600' },
  check: { marginLeft: 'auto' },
});
