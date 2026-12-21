# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe ExternalInvoiceHelper do
  describe "#abo_magazin_invoice_issued_at" do
    it "is the start of a Neuanmeldung" do
      role = Group::AboMagazin::Neuanmeldung.new(start_on: Date.new(2026, 3, 1))
      expect(helper.abo_magazin_invoice_issued_at(role)).to eq "01.03.2026"
    end

    it "is the day after the end of an Abonnent" do
      role = Group::AboMagazin::Abonnent.new(start_on: Date.new(2025, 1, 1), end_on: Date.new(2026, 12, 31))
      expect(helper.abo_magazin_invoice_issued_at(role)).to eq "01.01.2027"
    end

    it "is today if the Abonnent has no end" do
      role = Group::AboMagazin::Abonnent.new(start_on: Date.new(2025, 1, 1))
      expect(helper.abo_magazin_invoice_issued_at(role)).to eq I18n.l(Date.current)
    end
  end
end
