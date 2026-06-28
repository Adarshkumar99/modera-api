class CreateAnalysisResults < ActiveRecord::Migration[8.1]
  def change
    create_table :analysis_results do |t|
      t.references :comment,           null: false, foreign_key: true
      t.string     :label,             null: false
      t.decimal    :confidence,        precision: 5, scale: 4, null: false
      t.string     :detected_language
      t.text       :reason
      t.jsonb      :raw_response
      t.timestamps
    end
    add_index :analysis_results, :label
  end
end
