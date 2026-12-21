# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe SwissCoordinates do
  let(:one_meter_in_degrees) { 0.00002 }

  it "converts to lv03" do
    expect(described_class.new(2_700_000, 1_100_000).lv03).to eq([700_000, 100_000])
  end

  it "converts the swisstopo example to wgs84" do
    lat, long = described_class.new(2_700_000, 1_100_000).wgs84

    expect(lat).to be_within(one_meter_in_degrees).of(46.04413) # 46° 02' 38.87"
    expect(long).to be_within(one_meter_in_degrees).of(8.73050) # 8° 43' 49.79"
  end

  it "converts the saoseo hut to wgs84" do
    lat, long = described_class.new(2806080, 1141930).wgs84

    expect(lat).to be_within(one_meter_in_degrees).of(46.39705)
    expect(long).to be_within(one_meter_in_degrees).of(10.11861)
  end

  it "converts the projection origin in Bern to wgs84" do
    expect(described_class.new(2_600_000, 1_200_000).wgs84).to eq([46.95108, 7.43864])
  end
end
