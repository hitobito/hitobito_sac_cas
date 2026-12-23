# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

class People::CornercardUploadsCleanupJob < RecurringJob
  RETENTION_PERIOD = 1.month

  run_every 1.day

  private

  def perform_internal
    CornercardUpload.where(uploaded_at: ..RETENTION_PERIOD.ago).delete_all
  end
end
