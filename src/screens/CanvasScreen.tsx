import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, StyleSheet, Modal, Pressable, Alert, ActivityIndicator } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useCanvasRef } from '@shopify/react-native-skia';
import { DrawingCanvas } from '../engine/DrawingCanvas';
import { Toolbar } from '../components/Toolbar';
import { ColorPicker } from '../components/ColorPicker';
import { BrushPicker } from '../components/BrushPicker';
import { SliderControl } from '../components/SliderControl';
import { useCanvasStore } from '../store/canvasStore';
import { loadDocument, saveDocument } from '../services/persistence';
import { shareSnapshot } from '../services/export';

const AUTOSAVE_DEBOUNCE_MS = 800;

export function CanvasScreen() {
  const insets = useSafeAreaInsets();
  const canvasRef = useCanvasRef();

  const document = useCanvasStore((s) => s.document);
  const hydrated = useCanvasStore((s) => s.hydrated);
  const hydrate = useCanvasStore((s) => s.hydrate);
  const clearCanvas = useCanvasStore((s) => s.clearCanvas);
  const size = useCanvasStore((s) => s.size);
  const setSize = useCanvasStore((s) => s.setSize);
  const opacity = useCanvasStore((s) => s.opacity);
  const setOpacity = useCanvasStore((s) => s.setOpacity);

  const [sheet, setSheet] = useState<'brush' | 'color' | null>(null);
  const [exporting, setExporting] = useState(false);

  useEffect(() => {
    let cancelled = false;
    loadDocument().then((saved) => {
      if (cancelled) return;
      hydrate(saved ?? { ...useCanvasStore.getState().document, updatedAt: Date.now() });
    });
    return () => {
      cancelled = true;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const saveTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  useEffect(() => {
    if (!hydrated) return;
    if (saveTimer.current) clearTimeout(saveTimer.current);
    saveTimer.current = setTimeout(() => saveDocument(document), AUTOSAVE_DEBOUNCE_MS);
    return () => {
      if (saveTimer.current) clearTimeout(saveTimer.current);
    };
  }, [document, hydrated]);

  const handleClear = useCallback(() => {
    Alert.alert('Clear canvas?', 'This removes every stroke. This cannot be undone.', [
      { text: 'Cancel', style: 'cancel' },
      { text: 'Clear', style: 'destructive', onPress: clearCanvas },
    ]);
  }, [clearCanvas]);

  const handleShare = useCallback(async () => {
    const image = canvasRef.current?.makeImageSnapshot();
    if (!image) return;
    setExporting(true);
    try {
      await shareSnapshot(image);
    } catch (err) {
      Alert.alert('Couldn’t share', err instanceof Error ? err.message : 'Unknown error');
    } finally {
      setExporting(false);
    }
  }, [canvasRef]);

  if (!hydrated) {
    return (
      <View style={styles.loading}>
        <ActivityIndicator />
      </View>
    );
  }

  return (
    <View style={styles.fill}>
      <View style={{ paddingTop: insets.top }}>
        <Toolbar
          onOpenBrushPicker={() => setSheet('brush')}
          onOpenColorPicker={() => setSheet('color')}
          onShare={handleShare}
          onClear={handleClear}
        />
      </View>

      <View style={styles.canvasArea}>
        <DrawingCanvas canvasRef={canvasRef} />

        <View style={[styles.sliderRail, { paddingBottom: insets.bottom + 12 }]}>
          <SliderControl label="Size" value={size} min={1} max={200} onChange={setSize} />
          <SliderControl
            label="Opacity"
            value={opacity}
            min={0.02}
            max={1}
            onChange={setOpacity}
            formatValue={(v) => `${Math.round(v * 100)}%`}
          />
        </View>

        {exporting && (
          <View style={styles.exportOverlay}>
            <ActivityIndicator color="#fff" />
          </View>
        )}
      </View>

      <BottomSheet visible={sheet === 'brush'} onClose={() => setSheet(null)}>
        <BrushPicker />
      </BottomSheet>
      <BottomSheet visible={sheet === 'color'} onClose={() => setSheet(null)}>
        <ColorPicker />
      </BottomSheet>
    </View>
  );
}

function BottomSheet({
  visible,
  onClose,
  children,
}: {
  visible: boolean;
  onClose: () => void;
  children: React.ReactNode;
}) {
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={onClose}>
      <Pressable style={styles.backdrop} onPress={onClose} />
      <View style={styles.sheet}>{children}</View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1, backgroundColor: '#E9E9E9' },
  loading: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  canvasArea: { flex: 1, flexDirection: 'row' },
  sliderRail: {
    position: 'absolute',
    left: 8,
    top: 12,
    bottom: 0,
    justifyContent: 'flex-start',
    gap: 24,
  },
  exportOverlay: {
    ...StyleSheet.absoluteFill,
    backgroundColor: '#0006',
    alignItems: 'center',
    justifyContent: 'center',
  },
  backdrop: { flex: 1, backgroundColor: '#0004' },
  sheet: {
    backgroundColor: '#FFFFFF',
    borderTopLeftRadius: 20,
    borderTopRightRadius: 20,
    paddingBottom: 24,
  },
});
