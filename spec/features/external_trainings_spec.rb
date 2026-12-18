# frozen_string_literal: true

#  Copyright (c) 2024-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe "external_trainings", js: true do
  let(:admin) { people(:admin) }
  let(:mitglied) { people(:mitglied) }
  let(:mitglieder) { groups(:bluemlisalp_mitglieder) }

  before { sign_in(admin) }

  it "can create and destroy Externe Ausbildung" do
    sign_in(admin)
    visit history_group_person_path(group_id: mitglieder, id: mitglied)
    click_on "Erstellen"
    select "Dummy", from: "external_training_event_kind_id"
    fill_in "Name", with: "Schwimmkurs"
    fill_in "Anbieter", with: "Berner Ausbildungszentrum für fortgeschrittene Aquaristikkunst"
    fill_in "Startdatum", with: "01.03.2024"
    fill_in "Enddatum", with: "06.03.2024"
    fill_in "Ausbildungstage", with: "5"
    fill_in "Link", with: "https://wasser.example.com"
    fill_in "Bemerkung", with: "Bla"
    all("button", text: "Speichern").first.click

    expect(page).to have_css(".alert-success", text: "Schwimmkurs wurde erfolgreich erstellt.")

    within("#external_trainings") { click_on "Löschen" }
    accept_alert
    expect(page).to have_css(".alert-success",
      text: "Externe Ausbildung Schwimmkurs wurde erfolgreich gelöscht.")
  end

  it "shows create button only when section is expanded" do
    allow_any_instance_of(Person::HistoryController)
      .to receive(:history_sections_collapsed?).and_return(true)
    visit history_group_person_path(group_id: mitglieder, id: mitglied)

    section = find("section#external_trainings")
    expect(section).to have_no_link "Erstellen"

    section.click_button "Externe Ausbildungen"
    expect(section).to have_link "Erstellen"
  end

  it "can multiselect people" do
    sign_in(admin)
    visit history_group_person_path(group_id: mitglieder, id: mitglied)
    click_on "Erstellen"
    fill_in "Weitere Personen", with: "Tenzing"
    find(".option.active", text: "Norgay").click
    fill_in "Weitere Personen", with: "Paschke"
    find(".option.active", text: "Ida").click
  end

  it "reloads qualification infos", js: true do
    sign_in(admin)
    visit history_group_person_path(group_id: mitglieder, id: mitglied)
    click_on "Erstellen"
    fill_in "Name", with: "Skikurs"
    fill_in "Startdatum", with: "01.03.2024"
    fill_in "Enddatum", with: "06.03.2024"
    select "Dummy", from: "external_training_event_kind_id"
    expect(page).to have_css "turbo-frame p", text: "Verlängert existierende Qualifikation " \
      "Ski Leiter unmittelbar per 06.03.2024 (letztes Kursdatum)."
    select "SLK", from: "external_training_event_kind_id"
    expect(page).not_to have_css "turbo-frame p"
  end

  it "reloads qualification infos for tourenchef", js: true do
    tourenchef = people(:tourenchef)
    sign_in(tourenchef)
    visit new_group_person_external_training_path(
      group_id: groups(:bluemlisalp_ortsgruppe_ausserberg_touren_und_kurse), person_id: tourenchef
    )
    fill_in "Name", with: "Skikurs"
    select "Dummy", from: "external_training_event_kind_id"
    expect(page).to have_css "turbo-frame p", text: "Verlängert existierende Qualifikation " \
      "Ski Leiter unmittelbar per (letztes Kursdatum)."
  end
end
