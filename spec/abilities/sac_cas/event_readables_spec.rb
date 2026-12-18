# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe EventReadables do
  let(:person) { Fabricate(:person) }
  let(:tour) { events(:section_tour) }
  let(:course) { events(:top_course) }

  def accessible_events(user = person)
    Event.accessible_by(EventReadables.new(user.reload))
  end

  def create_role(type, group)
    type.create!(group: groups(group), person:)
  end

  it "excludes unpublished tour for sektion mitglied" do
    expect(accessible_events(people(:mitglied))).not_to include(tour)
  end

  it "includes published tour for sektion mitglied" do
    tour.update_columns(state: :published)

    expect(accessible_events(people(:mitglied))).to include(tour)
  end

  it "includes plain events for sektion mitglied" do
    event = Fabricate(:event, groups: [groups(:bluemlisalp)])

    expect(accessible_events(people(:mitglied))).to include(event)
  end

  it "excludes unpublished tour for tourenleiter of other sektion" do
    create_role(Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation,
      :matterhorn_touren_und_kurse)

    expect(accessible_events).not_to include(tour)
  end

  {
    Group::SektionsTourenUndKurse::Tourenchef => :bluemlisalp_touren_und_kurse,
    Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation => :bluemlisalp_touren_und_kurse,
    Group::SektionsFunktionaere::Administration => :bluemlisalp_funktionaere,
    Group::SektionsFunktionaere::AdministrationReadOnly => :bluemlisalp_funktionaere,
    Group::SektionsKommissionTouren::Mitglied => :bluemlisalp_kommission_touren,
    Group::FreigabeKomitee::Pruefer => :bluemlisalp_freigabekomitee,
    Group::Geschaeftsstelle::MitarbeiterLesend => :geschaeftsstelle
  }.each do |role_type, group|
    it "includes unpublished tour for #{role_type.sti_name}" do
      create_role(role_type, group)

      expect(accessible_events).to include(tour)
    end
  end

  it "includes unpublished tour for event leader from other sektion" do
    create_role(Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation,
      :matterhorn_touren_und_kurse)
    participation = Event::Participation.create!(person:, event: tour)
    Fabricate(Event::Role::Leader.sti_name, participation:)

    expect(accessible_events).to include(tour)
  end

  it "excludes created course for sektion mitglied" do
    course.update_columns(state: :created, globally_visible: true)

    expect(accessible_events(people(:mitglied))).not_to include(course)
  end

  it "includes created course for geschaeftsstelle mitarbeiter lesend" do
    course.update_columns(state: :created)
    create_role(Group::Geschaeftsstelle::MitarbeiterLesend, :geschaeftsstelle)

    expect(accessible_events).to include(course)
  end
end
