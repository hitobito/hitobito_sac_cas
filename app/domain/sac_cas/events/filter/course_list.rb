# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

module SacCas::Events::Filter::CourseList
  private

  def accessible_scope
    super.where.not(state: Event::Course.unpublished_states)
      .or(super.where(id: Event.accessible_by(EventReadables.new(user)).select(:id)))
  end
end
