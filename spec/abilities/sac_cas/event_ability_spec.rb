# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe EventAbility do
  let(:person) { Fabricate(:person) }
  let(:participation) { Event::Participation.create!(person:, event: events(:top_course)) }

  subject(:ability) { Ability.new(person.reload) }

  describe "manage_attachments" do
    [Event::Course::Role::Leader, Event::Course::Role::AssistantLeader].each do |role|
      before { Fabricate(role.sti_name, participation:) }

      it "may manage_attachments as #{role}" do
        expect(ability).to be_able_to(:manage_attachments, events(:top_course))
      end
    end

    it "may not manage_attachments without leader role" do
      participation.roles.destroy_all
      expect(ability).not_to be_able_to(:manage_attachments, events(:top_course))
    end
  end

  describe "layer_events_full" do
    let(:touren_group) { groups(:bluemlisalp_touren_und_kurse) }

    before do
      Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation.create!(group: touren_group,
        person: person)
    end

    it "may create tours in section" do
      expect(ability).to be_able_to(:create, Event::Tour.new(groups: [groups(:bluemlisalp)]))
    end

    it "may not create events in group" do
      expect(ability).not_to be_able_to(:create, Event.new(groups: [touren_group]))
    end

    it "may not create tours in ortsgruppe" do
      expect(ability).not_to be_able_to(:create,
        Event::Tour.new(groups: [groups(:bluemlisalp_ortsgruppe_ausserberg)]))
    end

    it "may not create tours in other section" do
      expect(ability).not_to be_able_to(:create, Event::Tour.new(groups: [groups(:matterhorn)]))
    end
  end

  describe Group::SektionsFunktionaere::Finanzen do
    before do
      Group::SektionsFunktionaere::Finanzen.create!(group: groups(:bluemlisalp_funktionaere),
        person: person)
    end

    it "may update tours in section" do
      expect(ability).to be_able_to(:update, events(:section_tour))
    end

    it "may not update tours in other section" do
      expect(ability).not_to be_able_to(:update,
        Event::Tour.new(groups: [groups(:matterhorn)]))
    end
  end

  describe "tourenchef_layer_events_manage" do
    let(:touren_group) { groups(:bluemlisalp_touren_und_kurse) }

    before do
      Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation.create!(group: touren_group,
        person: person)
    end

    [Event, Event::Course, Event::Tour].each do |event_class|
      describe event_class.sti_name do
        it "may create in section" do
          expect(ability).to be_able_to(:create, event_class.new(groups: [groups(:bluemlisalp)]))
        end

        it "may not create in group" do
          expect(ability).not_to be_able_to(:create, event_class.new(groups: [touren_group]))
        end

        it "may not create in ortsgruppe" do
          expect(ability).not_to be_able_to(:create,
            event_class.new(groups: [groups(:bluemlisalp_ortsgruppe_ausserberg)]))
        end

        it "may not create in other section" do
          expect(ability).not_to be_able_to(:create, event_class.new(groups: [groups(:matterhorn)]))
        end

        [:update, :assign_tags, :manage_attachments].each do |action|
          it "may #{action} if created by themselves" do
            expect(ability).to be_able_to(action, event_class.new(groups: [groups(:bluemlisalp)],
              creator: person))
          end

          it "may not #{action} if created by someone else" do
            expect(ability).not_to be_able_to(action, event_class.new(groups: [groups(:bluemlisalp)],
              creator: Fabricate(:person)))
          end
        end
      end
    end
  end

  describe "tour leadership" do
    let(:tour) { events(:section_tour) }
    let(:tour_participation) { Event::Participation.create!(person:, event: tour) }

    [Event::Role::Leader, Event::Role::AssistantLeader].each do |role|
      it "may access application_market as #{role}" do
        Fabricate(role.sti_name, participation: tour_participation)

        expect(ability).to be_able_to(:application_market, tour)
      end
    end

    it "may not access application_market as helper" do
      Fabricate(Event::Role::Helper.sti_name, participation: tour_participation)

      expect(ability).not_to be_able_to(:application_market, tour)
    end

    context "as contact" do
      before { tour.update_columns(contact_id: person.id) }

      [:application_market, :index_participations, :index_full_participations].each do |action|
        it "may #{action}" do
          expect(ability).to be_able_to(action, tour)
        end
      end

      it "may not update" do
        expect(ability).not_to be_able_to(:update, tour)
      end
    end

    it "may not access application_market of course as leader" do
      Fabricate(Event::Course::Role::Leader.sti_name, participation:)

      expect(ability).not_to be_able_to(:application_market, events(:top_course))
    end
  end

  describe Group::FreigabeKomitee::Pruefer do
    let(:tour) { events(:section_tour) }
    let!(:pruefer_role) { Group::FreigabeKomitee::Pruefer.create!(group: freigabe_komitee, person: person) }

    context "in sektion freigabe komitee" do
      let(:freigabe_komitee) { groups(:bluemlisalp_freigabekomitee) }

      it "may update matching tour" do
        expect(ability).to be_able_to(:update, tour)
      end

      it "may update tour if komitee covers only one of the responsibilities" do
        freigabe_komitee.event_approval_commission_responsibilities.destroy_all
        freigabe_komitee.event_approval_commission_responsibilities.create!(
          sektion: groups(:bluemlisalp),
          activity: event_activities(:wandern),
          target_group: event_target_groups(:kinder),
          subito: false
        )

        expect(ability).to be_able_to(:update, tour)
      end

      it "may not update tour if komitee covers another responsibility" do
        freigabe_komitee.event_approval_commission_responsibilities.destroy_all
        freigabe_komitee.event_approval_commission_responsibilities.create!(
          sektion: groups(:bluemlisalp),
          activity: event_activities(:wandern),
          target_group: event_target_groups(:kinder),
          subito: true
        )

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may update matching tour from ortsgruppe in same sektion" do
        tour.update!(groups: [groups(:bluemlisalp_ortsgruppe_ausserberg)])

        expect(ability).to be_able_to(:update, tour)
      end

      it "may not update tour from another sektion" do
        tour.update!(groups: [groups(:matterhorn)])

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may not update tour if komitee of pruefer role does not covers any of the responsibilities" do
        freigabe_komitee.event_approval_commission_responsibilities.destroy_all

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may not update tour without pruefer role" do
        pruefer_role.destroy!

        expect(ability).not_to be_able_to(:update, tour)
      end
    end

    context "in ortsgruppe freigabe komitee" do
      let(:freigabe_komitee) { groups(:bluemlisalp_ortsgruppe_ausserberg_freigabe_komitee) }

      before do
        tour.update!(groups: [groups(:bluemlisalp_ortsgruppe_ausserberg)])
      end

      it "may update matching tour" do
        expect(ability).to be_able_to(:update, tour)
      end

      it "may not update matching tour from upper sektion" do
        tour.update!(groups: [groups(:bluemlisalp)])

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may not update tour from an ortsgruppe in another sektion" do
        another_ortsgruppe = Fabricate(Group::Ortsgruppe.sti_name, parent: groups(:matterhorn), foundation_year: 2000)
        tour.update!(groups: [another_ortsgruppe])

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may not update tour if komitee of pruefer role does not covers any of the responsibilities" do
        freigabe_komitee.event_approval_commission_responsibilities.destroy_all

        expect(ability).not_to be_able_to(:update, tour)
      end

      it "may not update tour without pruefer role" do
        pruefer_role.destroy!

        expect(ability).not_to be_able_to(:update, tour)
      end
    end
  end

  context "unpublished events" do
    let(:tour) { events(:section_tour) }
    let(:course) { events(:top_course) }

    def create_role(type, group)
      type.create!(group: groups(group), person:)
    end

    it "may not show unpublished tour as sektion mitglied" do
      expect(Ability.new(people(:mitglied))).not_to be_able_to(:show, tour)
    end

    it "may show published tour as sektion mitglied" do
      tour.update_columns(state: :published)

      expect(Ability.new(people(:mitglied))).to be_able_to(:show, tour)
    end

    %w[draft review approved].each do |state|
      it "may not show #{state} tour as sektion mitglied" do
        tour.update_columns(state:)

        expect(Ability.new(people(:mitglied))).not_to be_able_to(:show, tour)
      end
    end

    it "may not show unpublished tour as tourenleiter of other sektion" do
      create_role(Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation,
        :matterhorn_touren_und_kurse)

      expect(ability).not_to be_able_to(:show, tour)
    end

    {
      Group::SektionsTourenUndKurse::Tourenchef => :bluemlisalp_touren_und_kurse,
      Group::SektionsTourenUndKurse::TourenleiterOhneQualifikation => :bluemlisalp_touren_und_kurse,
      Group::SektionsFunktionaere::Administration => :bluemlisalp_funktionaere,
      Group::SektionsFunktionaere::AdministrationReadOnly => :bluemlisalp_funktionaere,
      Group::SektionsKommissionTouren::Mitglied => :bluemlisalp_kommission_touren,
      Group::SektionsKommissionTouren::Praesidium => :bluemlisalp_kommission_touren,
      Group::FreigabeKomitee::Pruefer => :bluemlisalp_freigabekomitee,
      Group::Geschaeftsstelle::MitarbeiterLesend => :geschaeftsstelle
    }.each do |role_type, group|
      it "may show unpublished tour as #{role_type.sti_name}" do
        create_role(role_type, group)

        expect(ability).to be_able_to(:show, tour)
      end
    end

    it "may show unpublished tour as event leader" do
      participation = Event::Participation.create!(person:, event: tour)
      Fabricate(Event::Role::Leader.sti_name, participation:)

      expect(ability).to be_able_to(:show, tour)
    end

    context "of ortsgruppe without global visibility" do
      before do
        tour.update!(groups: [groups(:bluemlisalp_ortsgruppe_ausserberg)])
        tour.update_columns(globally_visible: false)
      end

      it "may show as sektion pruefer assigned to tour" do
        create_role(Group::FreigabeKomitee::Pruefer, :bluemlisalp_freigabekomitee)

        expect(ability).to be_able_to(:show, tour)
      end

      it "may not show as sektion pruefer not assigned to tour" do
        create_role(Group::FreigabeKomitee::Pruefer, :bluemlisalp_freigabekomitee)
        groups(:bluemlisalp_freigabekomitee).event_approval_commission_responsibilities.destroy_all

        expect(ability).not_to be_able_to(:show, tour)
      end
    end

    it "may not show created course as sektion mitglied" do
      course.update_columns(state: :created)

      expect(Ability.new(people(:mitglied))).not_to be_able_to(:show, course)
    end

    it "may show published course as sektion mitglied" do
      expect(Ability.new(people(:mitglied))).to be_able_to(:show, course)
    end

    it "may show created course as geschaeftsstelle mitarbeiter lesend" do
      course.update_columns(state: :created)
      create_role(Group::Geschaeftsstelle::MitarbeiterLesend, :geschaeftsstelle)

      expect(ability).to be_able_to(:show, course)
    end

    it "may not show created course as course leader" do
      course.update_columns(state: :created)
      Fabricate(Event::Course::Role::Leader.sti_name, participation:)

      expect(ability).not_to be_able_to(:show, course)
    end
  end
end
