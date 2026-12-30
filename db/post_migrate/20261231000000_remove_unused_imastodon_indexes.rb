# frozen_string_literal: true

class RemoveUnusedImastodonIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    remove_index :statuses, name: :index_statuses_on_visibility_and_id, algorithm: :concurrently, if_exists: true

    # スキーマには無く、本番にだけ残っているもの
    remove_index :statuses, name: :index_statuses_on_account_id_and_id, algorithm: :concurrently, if_exists: true
    remove_index :notifications, name: :index_notifications_on_id_and_account_id_and_activity_type, algorithm: :concurrently, if_exists: true
  end

  def down
    add_index :statuses, [:visibility, :id], name: :index_statuses_on_visibility_and_id, algorithm: :concurrently, where: '(local = TRUE OR uri IS NULL)', if_not_exists: true
  end
end
