import { fromJS } from 'immutable';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

import api from '@/mastodon/api';
import { convertPngToLosslessWebp } from '@/mastodon/utils/lossless_webp';

import { COMPOSE_UPLOAD_SUCCESS, uploadCompose, uploadComposeProgress } from '../compose';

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
});
