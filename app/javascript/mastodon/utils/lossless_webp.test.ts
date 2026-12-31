import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import { convertPngToLosslessWebp } from './lossless_webp';

const OPAQUE = [10, 20, 30, 255];

const pngChunk = (type: string, length = 0) => {
  const bytes = new Uint8Array(length + 12);
  new DataView(bytes.buffer).setUint32(0, length);
  bytes.set(new TextEncoder().encode(type), 4);
  return bytes;
};

const buildPng = ({ chunks = ['IHDR', 'IDAT'], size = 1000 } = {}) => {
  const parts = [new Uint8Array(8), ...chunks.map((type) => pngChunk(type))];
  const length = parts.reduce((sum, part) => sum + part.length, 0);

  return new File([...parts, new Uint8Array(size - length)], 'photo.png', {
    type: 'image/png',
  });
};

interface BrowserStub {
  pixels?: number[];
  webpPixels?: number[];
  width?: number;
  height?: number;
  encoded?: Blob;
}

// jsdom has no canvas, so these stand in for how a browser decodes and encodes images.
const stubBrowser = ({
  pixels = OPAQUE,
  webpPixels = pixels,
  width = 1,
  height = 1,
  encoded = new Blob([new Uint8Array(500)], { type: 'image/webp' }),
}: BrowserStub = {}) => {
  vi.stubGlobal(
    'createImageBitmap',
    vi.fn((image: Blob) =>
      Promise.resolve({
        width,
        height,
        pixels: image === encoded ? webpPixels : pixels,
        close: vi.fn(),
      }),
    ),
  );

  vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockImplementation(() => {
    let drawn: number[] = [];

    return {
      drawImage: (bitmap: { pixels: number[] }) => {
        drawn = bitmap.pixels;
      },
      getImageData: () => ({ data: new Uint8ClampedArray(drawn) }),
    } as unknown as RenderingContext;
  });

  vi.spyOn(HTMLCanvasElement.prototype, 'toBlob').mockImplementation(
    (callback) => {
      callback(encoded);
    },
  );
};

describe('convertPngToLosslessWebp', () => {
  beforeEach(() => {
    stubBrowser();
  });

  afterEach(() => {
    vi.restoreAllMocks();
    vi.unstubAllGlobals();
  });

  describe('不透過の PNG を渡したとき', () => {
    it('可逆 WebP のファイルに変換する', async () => {
      const converted = await convertPngToLosslessWebp(buildPng());

      expect(converted.type).toBe('image/webp');
      expect(converted.name).toBe('photo.webp');
      expect(converted.size).toBe(500);
    });
  });

  describe('PNG 以外の画像を渡したとき', () => {
    it('変換を試みず元のファイルを返す', async () => {
      const file = new File([new Uint8Array(1000)], 'photo.jpg', {
        type: 'image/jpeg',
      });

      expect(await convertPngToLosslessWebp(file)).toBe(file);
      expect(createImageBitmap).not.toHaveBeenCalled();
    });
  });

  describe('WebP にすると大きくなるとき', () => {
    it('元の PNG を返す', async () => {
      const file = buildPng({ size: 400 });

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('ブラウザが WebP の書き出しに対応していないとき', () => {
    it('元の PNG を返す', async () => {
      stubBrowser({
        encoded: new Blob([new Uint8Array(500)], { type: 'image/png' }),
      });
      const file = buildPng();

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('半透明の画素を含むとき', () => {
    it('元の PNG を返す', async () => {
      stubBrowser({ pixels: [...OPAQUE, 10, 20, 30, 128], width: 2 });
      const file = buildPng();

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('書き出した WebP の画素が元と違うとき', () => {
    it('元の PNG を返す', async () => {
      stubBrowser({ webpPixels: [10, 20, 31, 255] });
      const file = buildPng();

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('カラープロファイルが埋め込まれているとき', () => {
    it('元の PNG を返す', async () => {
      const file = buildPng({ chunks: ['IHDR', 'iCCP', 'IDAT'] });

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('画素数が多すぎるとき', () => {
    it('元の PNG を返す', async () => {
      stubBrowser({ width: 4097, height: 4096 });
      const file = buildPng();

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });

  describe('画像を読み込めないとき', () => {
    it('元の PNG を返す', async () => {
      vi.stubGlobal(
        'createImageBitmap',
        vi.fn(() => Promise.reject(new Error('Cannot decode'))),
      );
      const file = buildPng();

      expect(await convertPngToLosslessWebp(file)).toBe(file);
    });
  });
});
