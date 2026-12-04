# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'RemoveTagIdFromFavouriteTags' do
  context 'すべての行に name が入っているとき' do
    it 'tag_id 列を消す'
    it 'name を変えない'
  end

  context 'name が空で tag_id だけ入っている行があるとき' do
    it 'tags の名前で name を埋める'
  end

  context '埋める名前が、同じアカウント・同じ公開範囲の別の行の name と重なるとき' do
    it '重なる側の行を消す'
    it '重ならない行は残す'
  end
end
