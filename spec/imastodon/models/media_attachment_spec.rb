# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MediaAttachment, :attachment_processing do
  describe '投稿に添付された PNG を可逆 WebP にして保存する' do
    context '不透過の PNG を添付したとき' do
      let(:media) { Fabricate(:media_attachment, file: attachment_fixture('photo.png')) }

      it 'WebP として保存する' do
        expect(media)
          .to have_attributes(
            type: eq('image'),
            file_content_type: eq('image/webp'),
            file_file_name: end_with('.webp'),
            file_file_size: eq(File.size(media.file.path(:original)))
          )
        expect(FastImage.type(media.file.path(:original))).to eq :webp
      end

      it '原寸の画素は元の PNG と変わらない'
      it '縮小版も WebP になる'
    end

    context '透過 PNG を添付したとき' do
      it '透過を保ったまま WebP として保存する'
    end

    context 'JPEG を添付したとき' do
      it 'JPEG のまま保存する'
    end

    context '画素数の上限を超える PNG を添付したとき' do
      it '上限まで縮小してから WebP として保存する'
    end

    context 'リモートの投稿に PNG が添付されているとき' do
      it '変換せず PNG のまま保存する'
    end

    context 'WebP にすると大きくなる PNG を添付したとき' do
      it '小さい PNG のほうを残す'
    end

    context '一辺が WebP の上限を超える PNG を添付したとき' do
      it 'PNG のまま保存する'
    end
  end
end
