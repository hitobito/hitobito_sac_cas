# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class RenameSektionNamePlaceholder < ActiveRecord::Migration[8.0]
  def up
    replace(:custom_content_translations, :subject, "{sektion-name}", "{section-name}")
    replace(:action_text_rich_texts, :body, "{sektion-name}", "{section-name}",
      "record_type = 'CustomContent::Translation'")
  end

  def down
  end

  private

  def replace(table, column, from, to, condition = "TRUE")
    from, to = connection.quote(from), connection.quote(to)
    execute(<<~SQL.squish)
      UPDATE #{table}
      SET #{column} = REPLACE(#{column}, #{from}, #{to})
      WHERE #{condition} AND #{column} LIKE '%' || #{from} || '%'
    SQL
  end
end
