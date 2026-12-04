# frozen_string_literal: true

class RemoveTagIdFromFavouriteTags < ActiveRecord::Migration[8.1]
  def up
    safety_assured { remove_column :favourite_tags, :tag_id }
  end

  def down
    add_reference :favourite_tags, :tag, foreign_key: { on_delete: :cascade }, index: false
    add_index :favourite_tags, [:account_id, :tag_id], unique: true
  end
end
