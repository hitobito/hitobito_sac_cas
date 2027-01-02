# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe Group::LogController, versioning: true do
  render_views

  let(:clubhuetten) { Group::SektionsClubhuetten.create!(parent: groups(:bluemlisalp_funktionaere)) }
  let!(:hut) { Group::SektionsClubhuette.create!(parent: clubhuetten, name: "Blüemlisalphütte") }
  let(:hut_info) { hut.hut_info }

  before { sign_in(people(:admin)) }

  it "lists hut info changes in the log of the hut group" do
    hut_info.update!(owner: "Sektion Blüemlisalp", public_description: "Schöne Hütte")
    hut_info.opening_shelter.update!(january: "yes")
    hut_info.hut_offerings << hut_offerings(:drinks)

    get :index, params: {group_id: hut.id}

    expect(response.body).to include("Eigentümer wurde auf <i>Sektion Blüemlisalp</i> gesetzt.")
    expect(response.body).to include("<div>Beschreibung öffentlich (de) Von Hüttendaten wurde " \
      "auf <i>Schöne Hütte</i> gesetzt.</div>")
    expect(response.body).to include("<i>Öffnungszeiten Schutzraum</i> wurde aktualisiert: " \
      "Januar wurde von <i>Nein</i> auf <i>Ja</i> geändert.")
    expect(response.body).to include("Hüttenangebot <i>Getränke</i> wurde hinzugefügt.")
  end
end
