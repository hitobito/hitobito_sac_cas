# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe HutOpening do
  let(:clubhuetten) { Group::SektionsClubhuetten.create!(parent: groups(:bluemlisalp_funktionaere)) }
  let!(:hut) { Group::SektionsClubhuette.create!(parent: clubhuetten, name: "Blüemlisalphütte") }
  let(:attended) { hut.hut_info.opening_attended }
  let(:shelter) { hut.hut_info.opening_shelter }

  it "defaults every month to no" do
    expect(HutOpening::MONTHS.map { |month| attended.send(month) }.uniq).to eq(["no"])
  end

  it "accepts the known states" do
    attended.attributes = {january: "yes", february: "partial", march: "no"}

    expect(attended).to be_valid
  end

  it "rejects unknown states" do
    attended.july = "maybe"

    expect(attended).not_to be_valid
    expect(attended.errors).to include(:july)
  end

  it "translates month values with the shared labels" do
    attended.january = "partial"

    expect(attended.january_label).to eq("Teilweise")
  end

  it "names the opening by its role in the hut info" do
    expect(attended.to_s).to eq("Bewartungszeiten")
    expect(shelter.to_s).to eq("Öffnungszeiten Schutzraum")
  end

  context "paper trail", versioning: true do
    it "logs changes of the attended opening on the group" do
      expect { attended.update!(january: "yes") }.to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.main).to eq(hut)
      expect(version.item_label).to eq("Bewartungszeiten")
    end

    it "logs changes of the shelter opening on the group" do
      expect { shelter.update!(december: "partial") }.to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.main).to eq(hut)
      expect(version.item_label).to eq("Öffnungszeiten Schutzraum")
    end
  end
end
