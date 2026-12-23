# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class SetStaticGroupNames < ActiveRecord::Migration[8.0]
  NAMES = {
    "Group::SektionsKommissionHuetten" => "Kommission Hütten",
    "Group::SektionsKommissionTouren" => "Kommission Touren",
    "Group::SektionsKommissionUmweltUndKultur" => "Kommission Umwelt und Kultur",
    "Group::SektionsVorstand" => "Vorstand"
  }.freeze

  def up
    NAMES.each do |type, name|
      execute <<~SQL.squish
        UPDATE groups SET name = #{quote(name)}, short_name = NULL
        WHERE type = #{quote(type)}
      SQL
    end
  end

  def down
  end
end
