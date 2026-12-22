# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

class RenameTourenchefMayEditToManuallyAssignable < ActiveRecord::Migration[8.0]
  def change
    rename_column :qualification_kinds, :tourenchef_may_edit, :manually_assignable
  end
end
