# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

module Groups::Hut
  extend ActiveSupport::Concern

  included do
    has_one :hut_info, foreign_key: :group_id, inverse_of: :group, dependent: :destroy

    after_create :create_hut_info!
  end
end
