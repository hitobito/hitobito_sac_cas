# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class CreateHutInfos < ActiveRecord::Migration[8.0]
  MONTHS = %w[january february march april may june july august september october november
    december].freeze
  HUT_TYPES = %w[Group::Sektionshuette Group::SektionsClubhuette Group::SacCasClubhuette
    Group::SacCasPrivathuette].freeze

  def up
    create_hut_openings
    create_hut_offerings
    create_hut_infos
    create_hut_info_offerings
    create_hut_infos_for_existing_huts
  end

  def down
    drop_table :hut_info_offerings
    HutInfo.drop_translation_table!
    drop_table :hut_infos
    HutOffering.drop_translation_table!
    drop_table :hut_offerings
    drop_table :hut_openings
  end

  private

  def create_hut_openings
    create_table :hut_openings do |t|
      MONTHS.each { |month| t.string month, null: false, default: "no" }
    end
  end

  def create_hut_offerings
    create_table :hut_offerings do |t|
      t.belongs_to :parent, null: true
      t.string :key, null: false, index: {unique: true}
      t.integer :order, null: false
      t.datetime :deleted_at
      t.timestamps
    end

    HutOffering.create_translation_table!(label: {type: :string, null: false})
  end

  def create_hut_infos
    create_table :hut_infos do |t|
      t.belongs_to :group, null: false, index: {unique: true}, foreign_key: true
      t.string :owner
      t.string :region
      t.integer :lv95_x
      t.integer :lv95_y
      t.integer :lv03_x
      t.integer :lv03_y
      t.decimal :wgs84_lat, precision: 7, scale: 5
      t.decimal :wgs84_long, precision: 8, scale: 5
      t.integer :beds_attended
      t.integer :beds_shelter
      t.integer :tourism_key
      t.integer :ohrs_key
      t.boolean :data_management_sac, null: false, default: false
      t.boolean :insurance_discount, null: false, default: false
      t.references :opening_attended, null: false, foreign_key: {to_table: :hut_openings}
      t.references :opening_shelter, null: false, foreign_key: {to_table: :hut_openings}
    end

    HutInfo.create_translation_table!(public_description: {type: :text, null: true})
  end

  def create_hut_info_offerings
    create_table :hut_info_offerings, id: false do |t|
      t.belongs_to :hut_info, null: false
      t.belongs_to :hut_offering, null: false
      t.index [:hut_info_id, :hut_offering_id], unique: true
    end
  end

  def create_hut_infos_for_existing_huts
    group_ids = select_values(
      "SELECT id FROM groups WHERE type IN (#{HUT_TYPES.map { |t| quote(t) }.join(", ")})"
    )
    group_ids.each do |group_id|
      attended_id, shelter_id = 2.times.map do
        select_value("INSERT INTO hut_openings DEFAULT VALUES RETURNING id")
      end
      execute <<~SQL.squish
        INSERT INTO hut_infos (group_id, opening_attended_id, opening_shelter_id)
        VALUES (#{group_id.to_i}, #{attended_id.to_i}, #{shelter_id.to_i})
      SQL
    end
  end
end
