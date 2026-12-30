// Canvas gives up on huge images and reading back pixels needs 4 bytes each.

// Drawing to a canvas converts colors to sRGB, which loses wide-gamut colors.
const drawToCanvas = async (image: Blob) => {
  const bitmap = await createImageBitmap(image);

  try {
    const canvas = document.createElement('canvas');
    canvas.width = bitmap.width;
    canvas.height = bitmap.height;

    const context = canvas.getContext('2d', { willReadFrequently: true });
    if (!context) throw new Error('Canvas is not available');

    context.drawImage(bitmap, 0, 0);

    return { canvas };
  } finally {
    bitmap.close();
  }
};

const encodeToWebp = (canvas: HTMLCanvasElement) =>
  new Promise<Blob | null>((resolve) => {
    // Browsers that support lossless WebP use it only when the quality is 1.
    canvas.toBlob(resolve, 'image/webp', 1);
  });

const convert = async (file: File) => {
  const { canvas } = await drawToCanvas(file);
  const webp = await encodeToWebp(canvas);
  // Browsers that cannot encode WebP return PNG instead.
  if (webp?.type !== 'image/webp') return file;
  if (webp.size >= file.size) return file;

  return new File([webp], file.name.replace(/\.png$/i, '.webp'), {
    type: 'image/webp',
  });
};

/**
 * Converts an opaque PNG to lossless WebP to reduce the upload size.
 * Returns the given file as is when it cannot be converted without any loss,
 * because the server also tries the same conversion.
 */
export const convertPngToLosslessWebp = async (file: File) => {
  if (file.type !== 'image/png') return file;

  return convert(file);
};
