# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class Export::CornercardApplicationsUploadJob < RecurringJob
  self.use_background_job_logging = true

  run_every 1.week

  def perform_internal
    return if sftp_config.blank?

    pending_ids = CornercardUpload.pending.pluck(:id)
    return if pending_ids.empty?

    uploads = CornercardUpload.where(id: pending_ids)
    xlsx_data = Export::Tabular::People::CornercardApplications.xlsx(uploads)
    file_path = remote_file_path
    sftp.upload_file(xlsx_data, file_path)
    log_entry(uploads)
    uploads.update_all(uploaded_at: Time.current)
  end

  private

  def sftp
    @sftp ||= Sftp.new(sftp_config)
  end

  def sftp_config
    Settings.cornercard.config
  end

  def remote_file_path
    "cornercard_antraege_#{Time.current.strftime("%Y%m%d_%H%M")}.xlsx"
  end

  def log_entry(uploads)
    person_ids = uploads.joins(:person).pluck(:person_id)
    HitobitoLogEntry.create!(
      category: "cornercard",
      level: "info",
      message: "Cornèrcard export: #{uploads.count} Anträge hochgeladen",
      payload: person_ids.to_json
    )
  end

  def next_run = interval.from_now.midnight + 10.minutes
end
