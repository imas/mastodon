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
    const { data } = context.getImageData(0, 0, canvas.width, canvas.height);

    return { canvas, data };
  } finally {
    bitmap.close();
  }
};

const isOpaque = (data: Uint8ClampedArray) => {
  for (let i = 3; i < data.length; i += 4) {
    if (data[i] !== 255) return false;
  }

  return true;
};

const isSamePixels = (a: Uint8ClampedArray, b: Uint8ClampedArray) =>
  a.length === b.length && a.every((value, i) => value === b[i]);

const encodeToWebp = (canvas: HTMLCanvasElement) =>
  new Promise<Blob | null>((resolve) => {
    // Browsers that support lossless WebP use it only when the quality is 1.
    canvas.toBlob(resolve, 'image/webp', 1);
  });

const convert = async (file: File) => {
  const { canvas, data } = await drawToCanvas(file);
  // Canvas premultiplies alpha, which changes the colors of translucent pixels.
  if (!isOpaque(data)) return file;

  const webp = await encodeToWebp(canvas);
  // Browsers that cannot encode WebP return PNG instead.
  if (webp?.type !== 'image/webp') return file;
  if (webp.size >= file.size) return file;

  // Some browsers encode lossily, or add noise to prevent fingerprinting.
  const { data: webpData } = await drawToCanvas(webp);
  if (!isSamePixels(data, webpData)) return file;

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
