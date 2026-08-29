import React from 'react';
import { View, Pressable, StyleSheet, Text } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useCanvasStore } from '../store/canvasStore';
import { BRUSHES } from '../engine/brushes';

type Props = {
  onOpenBrushPicker: () => void;
  onOpenColorPicker: () => void;
  onShare: () => void;
  onClear: () => void;
};

export function Toolbar({ onOpenBrushPicker, onOpenColorPicker, onShare, onClear }: Props) {
  const tool = useCanvasStore((s) => s.tool);
  const setTool = useCanvasStore((s) => s.setTool);
  const brushId = useCanvasStore((s) => s.brushId);
  const color = useCanvasStore((s) => s.color);
  const undo = useCanvasStore((s) => s.undo);
  const redo = useCanvasStore((s) => s.redo);
  const canUndo = useCanvasStore((s) => s.document.strokes.length > 0);
  const canRedo = useCanvasStore((s) => s.redoStack.length > 0);

  return (
    <View style={styles.bar}>
      <View style={styles.group}>
        <IconButton icon="arrow-undo" onPress={undo} disabled={!canUndo} />
        <IconButton icon="arrow-redo" onPress={redo} disabled={!canRedo} />
      </View>

      <View style={styles.group}>
        <Pressable onPress={onOpenBrushPicker} style={styles.brushButton}>
          <Ionicons name={BRUSHES[brushId].icon as any} size={18} color="#1A1A1A" />
          <Text style={styles.brushLabel}>{BRUSHES[brushId].name}</Text>
        </Pressable>
        <IconButton icon="brush" active={tool === 'brush'} onPress={() => setTool('brush')} />
        <IconButton
          icon="backspace-outline"
          active={tool === 'eraser'}
          onPress={() => setTool('eraser')}
        />
        <Pressable onPress={onOpenColorPicker} style={[styles.swatch, { backgroundColor: color }]} />
      </View>

      <View style={styles.group}>
        <IconButton icon="trash-outline" onPress={onClear} />
        <IconButton icon="share-outline" onPress={onShare} />
      </View>
    </View>
  );
}

function IconButton({
  icon,
  onPress,
  active,
  disabled,
}: {
  icon: keyof typeof Ionicons.glyphMap;
  onPress: () => void;
  active?: boolean;
  disabled?: boolean;
}) {
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      style={[styles.iconButton, active && styles.iconButtonActive, disabled && styles.iconButtonDisabled]}
    >
      <Ionicons name={icon} size={20} color={active ? '#FFFFFF' : disabled ? '#CCC' : '#1A1A1A'} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  bar: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 12,
    paddingVertical: 10,
    backgroundColor: '#F5F5F5EE',
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: '#0002',
  },
  group: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  iconButton: {
    width: 38,
    height: 38,
    borderRadius: 19,
    alignItems: 'center',
    justifyContent: 'center',
  },
  iconButtonActive: { backgroundColor: '#1A1A1A' },
  iconButtonDisabled: { opacity: 0.4 },
  brushButton: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 10,
    height: 38,
    borderRadius: 19,
    backgroundColor: '#0000000A',
  },
  brushLabel: { fontSize: 13, fontWeight: '500', color: '#1A1A1A' },
  swatch: {
    width: 30,
    height: 30,
    borderRadius: 15,
    borderWidth: 2,
    borderColor: '#FFFFFF',
    shadowColor: '#000',
    shadowOpacity: 0.2,
    shadowRadius: 2,
    shadowOffset: { width: 0, height: 1 },
  },
});
