# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe HutOffering do
  let(:gastronomy) { hut_offerings(:gastronomy) }
  let(:drinks) { hut_offerings(:drinks) }

  def hut_info
    clubhuetten = Group::SektionsClubhuetten.create!(parent: groups(:bluemlisalp_funktionaere))
    Group::SektionsClubhuette.create!(parent: clubhuetten, name: "Blüemlisalphütte").hut_info
  end

  describe "validations" do
    it "accepts keys with lowercase letters, digits, underscores and dashes" do
      offering = HutOffering.new(parent: gastronomy, key: "half-board_2", order: 3, label: "Vollpension")

      expect(offering).to be_valid
    end

    ["Half board", "Halbpension", "half.board", ""].each do |key|
      it "rejects key #{key.inspect}" do
        offering = HutOffering.new(parent: gastronomy, key: key, order: 3, label: "Vollpension")

        expect(offering).not_to be_valid
        expect(offering.errors).to include(:key)
      end
    end

    it "rejects an existing key" do
      offering = HutOffering.new(parent: gastronomy, key: "drinks", order: 3, label: "Vollpension")

      expect(offering).not_to be_valid
      expect(offering.errors).to include(:key)
    end

    it "rejects an existing label within the same parent" do
      offering = HutOffering.new(parent: gastronomy, key: "drinks2", order: 3, label: "Getränke")

      expect(offering).not_to be_valid
      expect(offering.errors).to include(:label)
    end

    it "rejects a parent that is not a main offering" do
      offering = HutOffering.new(parent: drinks, key: "beer", order: 1, label: "Bier")

      expect(offering).not_to be_valid
      expect(offering.errors).to include(:parent_id)
    end
  end

  describe "#destroy" do
    it "refuses to destroy a main offering with undeleted children" do
      expect(gastronomy.destroy).to be false
      expect(gastronomy.errors[:base]).to be_present
      expect(HutOffering.exists?(gastronomy.id)).to be true
    end

    it "soft deletes an offering assigned to a hut info" do
      hut_info.hut_offerings << drinks

      drinks.destroy

      expect(drinks.reload.deleted_at).to be_present
    end

    it "soft deletes a main offering with only deleted children" do
      hut_offering = hut_offerings(:twint)
      hut_info.hut_offerings << hut_offering
      hut_offering.destroy
      payment = hut_offerings(:payment)

      payment.destroy

      expect(payment.reload.deleted_at).to be_present
    end

    it "really destroys an unused offering" do
      drinks.destroy

      expect(HutOffering.with_deleted.exists?(drinks.id)).to be false
    end
  end

  describe ".assignable" do
    it "excludes deleted offerings" do
      hut_info.hut_offerings << drinks
      drinks.destroy

      expect(HutOffering.assignable).not_to include(drinks)
    end

    it "includes given deleted offerings" do
      hut_info.hut_offerings << drinks
      drinks.destroy

      expect(HutOffering.assignable([drinks.id])).to include(drinks)
    end
  end
end
