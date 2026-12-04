# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db', 'post_migrate', '20261204030507_remove_tag_id_from_favourite_tags.rb')

RSpec.describe RemoveTagIdFromFavouriteTags do
  let(:migration) { described_class.new }
  let(:connection) { ActiveRecord::Base.connection }
  let(:account) { Fabricate(:account) }

  # テスト DB は列を消した後の schema.rb から作られるので、消す前の形に戻してから流す。
  # Postgres の DDL はトランザクションの中で巻き戻るので、他のテストには残らない
  before do
    unless connection.column_exists?(:favourite_tags, :tag_id)
      connection.add_reference :favourite_tags, :tag, foreign_key: { on_delete: :cascade }, index: false
      connection.add_index :favourite_tags, [:account_id, :tag_id], unique: true
    end
    FavouriteTag.reset_column_information
  end

  after { FavouriteTag.reset_column_information }

  # モデルは tag_id を無視するので、消す前の行は SQL で入れる
  def insert_favourite_tag(name:, tag: nil, visibility: 0)
    connection.select_value(<<~SQL.squish)
      INSERT INTO favourite_tags (account_id, tag_id, name, visibility, created_at, updated_at)
      VALUES (#{account.id}, #{tag&.id || 'NULL'}, #{connection.quote(name)}, #{visibility}, now(), now())
      RETURNING id
    SQL
  end

  context 'すべての行に name が入っているとき' do
    it 'tag_id 列を消す' do
      insert_favourite_tag(name: 'imastodon', tag: Fabricate(:tag, name: 'imastodon'))

      migration.up

      expect(connection.column_exists?(:favourite_tags, :tag_id)).to be false
    end

    it 'name を変えない' do
      id = insert_favourite_tag(name: 'Imastodon', tag: Fabricate(:tag, name: 'imastodon'))

      migration.up

      expect(FavouriteTag.find(id).name).to eq 'Imastodon'
    end
  end

  # name への移し替えは rake タスク（imastodon:migrate_favourite_tags）で行う作りだったので、
  # 本番で流していなければ name が空の行が残っている
  context 'name が空で tag_id だけ入っている行があるとき' do
    it 'tags の名前で name を埋める' do
      id = insert_favourite_tag(name: nil, tag: Fabricate(:tag, name: 'imastodon'))

      migration.up

      expect(FavouriteTag.find(id).name).to eq 'imastodon'
    end
  end

  context '埋める名前が、同じアカウント・同じ公開範囲の別の行の name と重なるとき' do
    let(:tag) { Fabricate(:tag, name: 'imastodon') }
    let!(:named_id) { insert_favourite_tag(name: 'imastodon') }
    let!(:unnamed_id) { insert_favourite_tag(name: nil, tag: tag) }

    it '重なる側の行を消す' do
      migration.up

      expect(FavouriteTag.exists?(unnamed_id)).to be false
    end

    it '重ならない行は残す' do
      other_visibility_id = insert_favourite_tag(name: nil, tag: Fabricate(:tag, name: 'shinycolors'), visibility: 1)

      migration.up

      expect(FavouriteTag.find(named_id).name).to eq 'imastodon'
      expect(FavouriteTag.find(other_visibility_id).name).to eq 'shinycolors'
    end
  end
end
