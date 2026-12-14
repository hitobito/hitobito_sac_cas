#  Copyright (c) 2024-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe "wizards/signup/_section_fee_summary.html.haml" do
  include FormatHelper
  let(:group) { groups(:bluemlisalp) }
  let(:adult) { fees_for(:adult) }
  let(:family) { fees_for(:family) }
  let(:youth) { fees_for(:youth) }
  let(:date) { Time.zone.now.beginning_of_year }

  let(:dom) {
    Capybara::Node::Simple.new(@rendered)
  }

  def fees_for(beitragskategorie)
    Invoices::SacMemberships::SectionSignupFeePresenter.new(group, beitragskategorie, Person.new,
      date:)
  end

  it "is hidden if not active" do
    render locals: {adult:, family:, youth:, active: false}
    expect(dom).to have_css "aside.card.d-none"
  end

  it "is hidden if not active" do
    render locals: {adult:, family:, youth:, active: true}
    expect(dom).to have_css "aside.card:not(.d-none)"
  end

  it "renders label and amount" do
    render locals: {adult:, family:, youth:, active: true}
    expect(dom).to have_css "tr:nth-of-type(1) td:nth-of-type(1)", text: "Einzelmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(1) td:nth-of-type(2)",
      text: "CHF 127.00 + einmalige Eintrittsgebühr CHF 20.00"
    expect(dom).to have_css "tr:nth-of-type(2) td:nth-of-type(1)", text: "Familienmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(2) td:nth-of-type(2)",
      text: "CHF 179.00 + einmalige Eintrittsgebühr CHF 35.00"
    expect(dom).to have_css "tr:nth-of-type(3) td:nth-of-type(1)", text: "Jugendmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(3) td:nth-of-type(2)",
      text: "CHF 76.00 + einmalige Eintrittsgebühr CHF 15.00"
  end

  it "renders label and amount without entry fee" do
    render locals: {adult:, family:, youth:, active: true, skip_entry_fee: true}
    expect(dom).to have_css "tr:nth-of-type(1) td:nth-of-type(1)", text: "Einzelmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(1) td:nth-of-type(2)", text: "CHF 127.00"
    expect(dom).to have_css "tr:nth-of-type(2) td:nth-of-type(1)", text: "Familienmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(2) td:nth-of-type(2)", text: "CHF 179.00"
    expect(dom).to have_css "tr:nth-of-type(3) td:nth-of-type(1)", text: "Jugendmitgliedschaft"
    expect(dom).to have_css "tr:nth-of-type(3) td:nth-of-type(2)", text: "CHF 76.00"
  end

  context "discount hint" do
    before { SacMembershipConfig.update_all(valid_from: 2000) }

    let(:hint) { "Bei Eintritt ab dem 1. Juli erhältst du 50% Rabatt" }
    let(:date) { Date.new(2024, 6, 1) }

    it "is rendered below the table if requested" do
      render locals: {adult:, family:, youth:, active: true, show_discount_hint: true}
      expect(dom).to have_css "table + p", text: hint
    end

    it "is not rendered if not requested" do
      render locals: {adult:, family:, youth:, active: true}
      expect(dom).not_to have_css "p"
    end

    context "without discount ahead" do
      let(:date) { Date.new(2024, 5, 31) }

      it "is not rendered" do
        render locals: {adult:, family:, youth:, active: true, show_discount_hint: true}
        expect(dom).not_to have_css "p"
      end
    end
  end
end
