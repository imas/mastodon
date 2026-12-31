# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Paperclip::LazyThumbnail, :attachment_processing do
  describe '保存する画像の品質' do
    before { allow(Vips::Operation).to receive(:call).and_call_original }

    context 'JPEG を投稿に添付したとき' do
      it '原寸も縮小版も品質 90 で保存する' do
        Fabricate(:media_attachment, file: attachment_fixture('600x400.jpeg'))

        expect(Vips::Operation).to have_saved('VipsForeignSaveJpegFile', Q: 90).twice
      end
    end

    context '非可逆 WebP を投稿に添付したとき' do
      it '原寸も縮小版も品質 90 で保存し、細い赤線をくすませない' do
        Fabricate(:media_attachment, file: attachment_fixture('600x400.webp'))

        expect(Vips::Operation).to have_saved('VipsForeignSaveWebpFile', Q: 90, smart_subsample: true).twice
      end
    end

    context 'JPEG をアバターにしたとき' do
      it '品質 90 で保存する' do
        Fabricate(:account, avatar: attachment_fixture('600x400.jpeg'))

        expect(Vips::Operation).to have_saved('VipsForeignSaveJpegFile', Q: 90).once
      end
    end
  end

  def have_saved(saver, **options)
    have_received(:call).with(saver, anything, hash_including(options), any_args)
  end
end
