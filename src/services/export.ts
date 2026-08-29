import { ImageFormat, type SkImage } from '@shopify/react-native-skia';
import { File, Paths } from 'expo-file-system';
import * as Sharing from 'expo-sharing';

// The OS share sheet already offers "Save Image" / "Save to Photos", so a
// single share action covers export without a second permission-gated path.
export async function shareSnapshot(image: SkImage): Promise<void> {
  const bytes = image.encodeToBytes(ImageFormat.PNG, 100);
  const file = new File(Paths.cache, `canvas-export-${Date.now()}.png`);
  if (file.exists) file.delete();
  file.create();
  file.write(bytes);

  const canShare = await Sharing.isAvailableAsync();
  if (!canShare) {
    throw new Error('Sharing is not available on this device.');
  }
  await Sharing.shareAsync(file.uri, {
    mimeType: 'image/png',
    dialogTitle: 'Share your drawing',
  });
}
