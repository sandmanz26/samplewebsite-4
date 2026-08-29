import AsyncStorage from '@react-native-async-storage/async-storage';
import type { CanvasDocument } from '../types';

// Single fixed key: this app intentionally supports exactly one canvas
// (no multi-file / project browser), matching the persistence model to the
// product decision rather than building storage that a single-file UI never uses.
const STORAGE_KEY = '@procreate-lite/canvas-document';

export async function loadDocument(): Promise<CanvasDocument | null> {
  try {
    const raw = await AsyncStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as CanvasDocument;
  } catch (err) {
    console.warn('Failed to load saved canvas, starting fresh.', err);
    return null;
  }
}

export async function saveDocument(document: CanvasDocument): Promise<void> {
  try {
    await AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(document));
  } catch (err) {
    console.warn('Failed to save canvas.', err);
  }
}

export async function clearSavedDocument(): Promise<void> {
  try {
    await AsyncStorage.removeItem(STORAGE_KEY);
  } catch (err) {
    console.warn('Failed to clear saved canvas.', err);
  }
}
