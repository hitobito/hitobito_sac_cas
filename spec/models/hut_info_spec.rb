# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe HutInfo do
  let(:clubhuetten) { Group::SektionsClubhuetten.create!(parent: groups(:bluemlisalp_funktionaere)) }
  let!(:hut) { Group::SektionsClubhuette.create!(parent: clubhuetten, name: "Blüemlisalphütte") }
  let(:hut_info) { hut.hut_info }

  it "has two distinct persisted openings" do
    expect(hut_info.opening_attended).to be_persisted
    expect(hut_info.opening_shelter).to be_persisted
    expect(hut_info.opening_attended).not_to eq(hut_info.opening_shelter)
  end

  describe "validations" do
    it "accepts valid coordinates" do
      hut_info.attributes = {lv95_x: 2_600_000, lv95_y: 1_200_000}

      expect(hut_info).to be_valid
    end

    {
      lv95_x: [1_600_000, 3_000_000, 260_000],
      lv95_y: [2_200_000, 120_000, 10_000_000],
      lv03_x: [99_999, 1_000_000],
      lv03_y: [99_999, 1_000_000]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} #{value}" do
          hut_info.send(:"#{attr}=", value)

          expect(hut_info).not_to be_valid
          expect(hut_info.errors).to include(attr)
        end
      end
    end

    it "rejects wgs84_lat with more than two digits before the decimal point" do
      hut_info.wgs84_lat = 123.4

      expect(hut_info).not_to be_valid
      expect(hut_info.errors).to include(:wgs84_lat)
    end

    it "rejects wgs84_long with more than three digits before the decimal point" do
      hut_info.wgs84_long = 1234.5

      expect(hut_info).not_to be_valid
      expect(hut_info.errors).to include(:wgs84_long)
    end

    it "accepts a known region" do
      hut_info.region = "bern"

      expect(hut_info).to be_valid
      expect(hut_info.region_label).to eq("Berner Alpen")
    end

    it "rejects an unknown region" do
      hut_info.region = "mittelland"

      expect(hut_info).not_to be_valid
    end

    it "rejects main offerings" do
      new_info = HutInfo.new(group: hut, hut_offerings: [hut_offerings(:gastronomy)])

      expect(new_info).not_to be_valid
      expect(new_info.errors).to include(:hut_offerings)
    end

    it "accepts child offerings" do
      new_info = HutInfo.new(group: hut, hut_offerings: [hut_offerings(:drinks)])

      new_info.valid?
      expect(new_info.errors).not_to include(:hut_offerings)
    end
  end

  describe "coordinates" do
    it "derives lv03 and wgs84 from lv95" do
      hut_info.update!(lv95_x: 2_700_000, lv95_y: 1_100_000)

      expect(hut_info.reload).to have_attributes(
        lv03_x: 700_000, lv03_y: 100_000,
        wgs84_lat: BigDecimal("46.04413"), wgs84_long: BigDecimal("8.73050")
      )
    end

    it "clears lv03 and wgs84 when lv95 is removed" do
      hut_info.update!(lv95_x: 2_700_000, lv95_y: 1_100_000)
      hut_info.update!(lv95_x: nil)

      expect(hut_info.reload).to have_attributes(
        lv03_x: nil, lv03_y: nil, wgs84_lat: nil, wgs84_long: nil
      )
    end
  end

  context "paper trail", versioning: true do
    it "logs attribute changes on the group" do
      expect { hut_info.update!(owner: "Sektion Blüemlisalp") }
        .to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.event).to eq("update")
      expect(version.item).to eq(hut_info)
      expect(version.main).to eq(hut)
    end

    it "logs translated attribute changes on the group only once" do
      expect { hut_info.update!(public_description: "Schöne Hütte") }
        .to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.item_type).to eq(HutInfo::Translation.name)
      expect(version.main).to eq(hut)
    end

    it "logs added offerings on the group" do
      expect { hut_info.hut_offerings << hut_offerings(:drinks) }
        .to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.event).to eq("create")
      expect(version.item).to eq(hut_offerings(:drinks))
      expect(version.main).to eq(hut)
    end

    it "logs removed offerings on the group" do
      hut_info.hut_offerings << hut_offerings(:drinks)

      expect { hut_info.hut_offerings.destroy(hut_offerings(:drinks)) }
        .to change { PaperTrail::Version.count }.by(1)

      version = PaperTrail::Version.order(:created_at, :id).last
      expect(version.event).to eq("removed")
      expect(version.item).to eq(hut_offerings(:drinks))
      expect(version.main).to eq(hut)
    end
  end
end
