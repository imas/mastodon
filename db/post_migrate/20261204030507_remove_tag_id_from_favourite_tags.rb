# frozen_string_literal: true

class RemoveTagIdFromFavouriteTags < ActiveRecord::Migration[8.1]
  def up
    safety_assured do
      # 埋めると同じアカウント・同じ公開範囲の既存の行と重なるものは、同じタグの登録が既にあるので消す
      execute <<~SQL.squish
        DELETE FROM favourite_tags
        USING tags
        WHERE favourite_tags.tag_id = tags.id
          AND favourite_tags.name IS NULL
          AND EXISTS (
            SELECT 1 FROM favourite_tags AS named
            WHERE named.account_id = favourite_tags.account_id
              AND named.visibility = favourite_tags.visibility
              AND named.name = tags.name
          )
      SQL

      execute <<~SQL.squish
        UPDATE favourite_tags
        SET name = tags.name
        FROM tags
        WHERE favourite_tags.tag_id = tags.id
          AND favourite_tags.name IS NULL
      SQL

      remove_column :favourite_tags, :tag_id
    end
  end

  def down
    add_reference :favourite_tags, :tag, foreign_key: { on_delete: :cascade }, index: false
    add_index :favourite_tags, [:account_id, :tag_id], unique: true
  end
end
