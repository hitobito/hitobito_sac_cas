# frozen_string_literal: true

#  Copyright (c) 2024, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe "subscribers export", :js do
  let(:person) { people(:root) }
  let(:mailing_list) { mailing_lists(:newsletter) }

  before { sign_in(person) }

  it "starts recipients export" do
    visit group_mailing_list_subscriptions_path(
      group_id: mailing_list.group_id,
      mailing_list_id: mailing_list.id
    )

    click_link("Export")
    find_link("CSV").hover
    click_link("Empfänger Einzelpersonen")

    expect(page).to have_content(
      "Export wird im Hintergrund gestartet und kann nach Fertigstellung " \
      "auf der Übersicht \"Exporte und Aufgaben\""
    )
    expect(page).to have_css("#job-observations-link-with-badge .badge", text: 1)
  end

  it "starts recipient households export" do
    visit group_mailing_list_subscriptions_path(
      group_id: mailing_list.group_id,
      mailing_list_id: mailing_list.id
    )

    click_link("Export")
    find_link("CSV").hover
    click_link("Empfänger Familien")

    expect(page).to have_content(
      "Export wird im Hintergrund gestartet und kann nach Fertigstellung " \
      "auf der Übersicht \"Exporte und Aufgaben\""
    )
    expect(page).to have_css("#job-observations-link-with-badge .badge", text: 1)
  end
end
