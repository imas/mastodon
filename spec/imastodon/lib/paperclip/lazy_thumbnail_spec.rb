# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Paperclip::LazyThumbnail, :attachment_processing do
  describe '保存する画像の品質' do
    context 'JPEG を投稿に添付したとき' do
      it '原寸も縮小版も品質 90 で保存する'
    end

    context '非可逆 WebP を投稿に添付したとき' do
      it '原寸も縮小版も品質 90 で保存し、細い赤線をくすませない'
    end

    context 'JPEG をアバターにしたとき' do
      it '品質 90 で保存する'
    end
  end
end
