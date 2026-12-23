# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe PaperTrail::VersionChangesetPresenter, :draper_with_helpers, versioning: true do
  let(:view_context) { ActionController::Base.new.view_context }
  let(:clubhuetten) { Group::SektionsClubhuetten.create!(parent: groups(:bluemlisalp_funktionaere)) }
  let!(:hut) { Group::SektionsClubhuette.create!(parent: clubhuetten, name: "Blüemlisalphütte") }
  let(:version) { PaperTrail::Version.order(:created_at, :id).last }

  subject { PaperTrail::VersionChangesetPresenter.new(version, view_context).render }

  before { view_context.extend(FormatHelper, UtilityHelper) }

  it "translates hut opening month values" do
    hut.hut_info.opening_attended.update!(january: "partial")

    is_expected.to eq("<div>Januar wurde von <i>Nein</i> auf <i>Teilweise</i> geändert.</div>")
  end

  it "translates other enum values as before" do
    hut.hut_info.update!(region: "valais")

    is_expected.to eq("<div>Alpinregion wurde auf <i>Wallis</i> gesetzt.</div>")
  end
end
