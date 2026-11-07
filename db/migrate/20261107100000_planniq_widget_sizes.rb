# frozen_string_literal: true

# The size a person dragged a widget to, per page: { key => { "span", "width", "height" } }. See WidgetSizes.
class PlanniqWidgetSizes < ActiveRecord::Migration[7.1]
  def change
    create_table :planniq_widget_sizes do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :page, null: false
      t.jsonb :sizes, null: false, default: {}
      t.timestamps
      t.index %i[user_id page], unique: true
    end
  end
end
