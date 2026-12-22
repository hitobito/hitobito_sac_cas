# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

module SacCas::Event::Qualifier
  def issue
    return super unless participant?

    history_recalculator.issue
  end

  def revoke
    return super unless participant?

    history_recalculator.revoke
  end

  private

  def participant?
    role_kind == Qualifications::HistoryRecalculator::ROLE_KIND
  end

  def history_recalculator
    Qualifications::HistoryRecalculator.new(person, event)
  end
end
