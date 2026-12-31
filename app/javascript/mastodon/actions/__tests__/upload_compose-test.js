import { fromJS } from 'immutable';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import api from '@/mastodon/api';
import { convertPngToLosslessWebp } from '@/mastodon/utils/lossless_webp';

import { COMPOSE_UPLOAD_FAIL, COMPOSE_UPLOAD_SUCCESS, uploadCompose, uploadComposeProgress } from '../compose';

vi.mock('@/mastodon/api');
vi.mock('@/mastodon/utils/lossless_webp');

describe('uploadCompose', () => {
  const png = new File([new Uint8Array(1000)], 'photo.png', { type: 'image/png' });
  const webp = new File([new Uint8Array(400)], 'photo.webp', { type: 'image/webp' });
  const post = vi.fn();
  const dispatch = vi.fn();

  const state = fromJS({
    compose: { media_attachments: [], pending_media_attachments: 0, quoted_status_id: null },
  });
  const getState = () => ({
    compose: state.get('compose'),
    getIn: path => state.getIn(path),
  });

  beforeEach(() => {
    vi.mocked(api).mockReturnValue({ post });
    vi.mocked(convertPngToLosslessWebp).mockResolvedValue(webp);
    post.mockResolvedValue({ status: 200, data: { id: '1' } });
  });

  afterEach(() => {
    vi.clearAllMocks();
  });

  const upload = async () => {
    uploadCompose([png])(dispatch, getState);
    await vi.waitFor(() => {
      expect(dispatch).toHaveBeenCalledWith(expect.objectContaining({ type: COMPOSE_UPLOAD_SUCCESS }));
    });
  };

  it('変換を試みた結果のファイルを送る', async () => {
    await upload();

    expect(convertPngToLosslessWebp).toHaveBeenCalledWith(png);
    expect(post.mock.calls[0][1].get('file').name).toBe('photo.webp');
  });

  it('進捗は実際に送るファイルの大きさを基準にする', async () => {
    await upload();
    post.mock.calls[0][2].onUploadProgress({ loaded: 400 });

    expect(dispatch).toHaveBeenLastCalledWith(uploadComposeProgress(400, 400));
  });

  describe('複数のファイルを選んだとき', () => {
    const first = new File([new Uint8Array(1000)], 'first.png', { type: 'image/png' });
    const second = new File([new Uint8Array(1000)], 'second.png', { type: 'image/png' });
    const results = () => dispatch.mock.calls
      .map(([action]) => action)
      .filter(({ type }) => [COMPOSE_UPLOAD_SUCCESS, COMPOSE_UPLOAD_FAIL].includes(type));

    beforeEach(() => {
      vi.mocked(convertPngToLosslessWebp).mockImplementation(file => Promise.resolve(file));
    });

    it('先に選んだファイルのほうが遅く終わっても、選んだ順に添付する', async () => {
      let finishFirst;
      post.mockImplementation((_, data) => data.get('file').name === 'first.png'
        ? new Promise(resolve => { finishFirst = () => resolve({ status: 200, data: { id: 'first' } }); })
        : Promise.resolve({ status: 200, data: { id: 'second' } }));

      uploadCompose([first, second])(dispatch, getState);
      await vi.waitFor(() => expect(post).toHaveBeenCalledTimes(2));
      await new Promise(resolve => setTimeout(resolve, 10));
      finishFirst();
      await vi.waitFor(() => expect(results()).toHaveLength(2));

      expect(results().map(({ media }) => media.id)).toEqual(['first', 'second']);
    });

    it('先に選んだファイルが失敗しても、次のファイルは添付する', async () => {
      post.mockImplementation((_, data) => data.get('file').name === 'first.png'
        ? Promise.reject(new Error('failed'))
        : Promise.resolve({ status: 200, data: { id: 'second' } }));

      uploadCompose([first, second])(dispatch, getState);
      await vi.waitFor(() => expect(results()).toHaveLength(2));

      expect(results().map(({ type }) => type)).toEqual([COMPOSE_UPLOAD_FAIL, COMPOSE_UPLOAD_SUCCESS]);
    });
  });
});
