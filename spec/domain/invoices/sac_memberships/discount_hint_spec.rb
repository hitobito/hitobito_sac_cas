# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Invoices::SacMemberships::DiscountHint do
  let(:config) { sac_membership_configs(:"2024") }

  def hint_on(month, day) = described_class.new(config, Date.new(2024, month, day)).to_s

  let(:first_discount) do
    "Bei Eintritt ab dem 1. Juli erhältst du 50% Rabatt auf den jährlichen Beitrag des " \
      "laufenden Jahres. Davon ausgenommen ist die Eintrittsgebühr, welche vollumfänglich " \
      "verrechnet wird."
  end

  let(:waived) do
    "Bei Eintritt ab dem 1. Oktober entfällt der jährliche Beitrag des laufenden Jahres. " \
      "Die Eintrittsgebühr wird verrechnet."
  end

  it "is blank until one month before the first discount date" do
    expect(hint_on(5, 31)).to be_nil
  end

  it "announces the first discount one month ahead" do
    expect(hint_on(6, 1)).to eq first_discount
    expect(hint_on(6, 30)).to eq first_discount
  end

  it "describes the current discount until one month before the next discount date" do
    expect(hint_on(7, 1)).to eq first_discount
    expect(hint_on(8, 31)).to eq first_discount
  end

  it "announces the waived annual fee one month ahead" do
    expected = "Bei Eintritt vor dem 1. Oktober erhältst du 50% Rabatt auf den jährlichen " \
      "Beitrag des laufenden Jahres. Bei Eintritt ab dem 1. Oktober entfällt der jährliche " \
      "Beitrag des laufenden Jahres. Die Eintrittsgebühr wird verrechnet."
    expect(hint_on(9, 1)).to eq expected
    expect(hint_on(9, 30)).to eq expected
  end

  it "describes the waived annual fee from the last discount date" do
    expect(hint_on(10, 1)).to eq waived
    expect(hint_on(12, 31)).to eq waived
  end

  context "with last discount below 100%" do
    before { config.discount_percent_2 = 75 }

    it "announces the next discount one month ahead" do
      expect(hint_on(9, 1)).to eq "Bei Eintritt vor dem 1. Oktober erhältst du 50% Rabatt " \
        "auf den jährlichen Beitrag des laufenden Jahres. Bei Eintritt ab dem 1. Oktober " \
        "erhältst du 75% Rabatt auf den jährlichen Beitrag des laufenden Jahres. " \
        "Die Eintrittsgebühr wird verrechnet."
    end

    it "describes the last discount" do
      expect(hint_on(10, 1)).to eq "Bei Eintritt ab dem 1. Oktober erhältst du 75% Rabatt " \
        "auf den jährlichen Beitrag des laufenden Jahres. Die Eintrittsgebühr wird verrechnet."
    end
  end

  context "with three discount dates" do
    before do
      config.attributes = {
        discount_date_1: "1.4.", discount_percent_1: 25,
        discount_date_2: "1.7.", discount_percent_2: 50,
        discount_date_3: "1.10.", discount_percent_3: 100
      }
    end

    it "describes each discount and announces the following one month ahead" do
      expect(hint_on(3, 1)).to start_with "Bei Eintritt ab dem 1. April erhältst du 25% Rabatt"
      expect(hint_on(5, 31)).to start_with "Bei Eintritt ab dem 1. April erhältst du 25% Rabatt"
      expect(hint_on(6, 1)).to start_with "Bei Eintritt vor dem 1. Juli erhältst du 25% Rabatt"
      expect(hint_on(8, 31)).to eq first_discount
      expect(hint_on(9, 1)).to start_with "Bei Eintritt vor dem 1. Oktober erhältst du 50% Rabatt"
      expect(hint_on(10, 1)).to eq waived
    end
  end

  it "is blank without discount dates" do
    config.attributes = {discount_date_1: nil, discount_date_2: "", discount_date_3: nil}

    expect(hint_on(10, 1)).to be_nil
  end

  it "is blank without config" do
    expect(described_class.new(nil, Date.new(2024, 10, 1)).to_s).to be_nil
  end
end
