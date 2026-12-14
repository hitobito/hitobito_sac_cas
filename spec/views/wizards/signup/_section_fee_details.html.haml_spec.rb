#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe "wizards/signup/_section_fee_details.html.haml" do
  let(:group) { groups(:bluemlisalp) }
  let(:date) { Time.zone.now.beginning_of_year }
  let(:presenter) do
    Invoices::SacMemberships::SectionSignupFeePresenter.new(group, :adult, Person.new, date:)
  end

  let(:dom) { Capybara::Node::Simple.new(@rendered) }

  it "is hidden if not active" do
    render locals: {presenter:, active: false}
    expect(dom).to have_css "aside.card.d-none"
  end

  it "is visible if active" do
    render locals: {presenter:, active: true}
    expect(dom).to have_css "aside.card:not(.d-none)"
  end

  it "renders title and positions" do
    render locals: {presenter:, active: true}
    expect(dom).to have_css "h2.card-title", text: "Einzelmitgliedschaft SAC Blüemlisalp"
    expect(dom).to have_css "tbody tr:nth-of-type(1) td:nth-of-type(1)", text: "CHF 127.00"
    expect(dom).to have_css "tbody tr:nth-of-type(1) td:nth-of-type(2)",
      text: "jährlicher Beitrag"
    expect(dom).to have_css "tbody tr:nth-of-type(2) td:nth-of-type(1)", text: "CHF 20.00"
    expect(dom).to have_css "tbody tr:nth-of-type(2) td:nth-of-type(2)",
      text: "+ einmalige Eintrittsgebühr"
    expect(dom).to have_css "tfoot td:nth-of-type(1)", text: "CHF 147.00"
    expect(dom).to have_css "tfoot td:nth-of-type(2)", text: "Total erstmalig"
  end

  context "discount hint" do
    before { SacMembershipConfig.update_all(valid_from: 2000) }

    let(:date) { Date.new(2024, 6, 1) }

    it "is rendered below the table if requested" do
      render locals: {presenter:, active: true, show_discount_hint: true}
      expect(dom).to have_css "table + p", text: "Bei Eintritt ab dem 1. Juli erhältst du 50% Rabatt"
    end

    it "is not rendered if not requested" do
      render locals: {presenter:, active: true}
      expect(dom).not_to have_css "p"
    end

    context "without discount ahead" do
      let(:date) { Date.new(2024, 5, 31) }

      it "is not rendered" do
        render locals: {presenter:, active: true, show_discount_hint: true}
        expect(dom).not_to have_css "p"
      end
    end
  end
end
