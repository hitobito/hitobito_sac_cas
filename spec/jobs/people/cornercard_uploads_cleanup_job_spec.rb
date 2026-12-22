# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe People::CornercardUploadsCleanupJob do
  subject(:job) { described_class.new }

  def create_upload(**attrs)
    CornercardUpload.create!(person: Fabricate(:person), nationality: "CH", **attrs)
  end

  it "deletes only uploads transmitted more than one month ago" do
    expired = create_upload(uploaded_at: 1.month.ago - 1.minute)
    recent = create_upload(uploaded_at: 1.month.ago + 1.minute)
    pending = create_upload(created_at: 1.year.ago)

    job.perform

    expect(CornercardUpload.all).to contain_exactly(recent, pending)
    expect(Person).to exist(expired.person_id)
  end

  it "runs daily" do
    expect(described_class.interval).to eq 1.day
  end

  it "is scheduled independently of cornercard config" do
    expect(JobManager.wagon_jobs).to include(described_class)
  end
end
