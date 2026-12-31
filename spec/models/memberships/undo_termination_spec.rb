# frozen_string_literal: true

#  Copyright (c) 2025-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe Memberships::UndoTermination, versioning: true do
  before { PaperTrail.request.controller_info = {mutation_id: Random.uuid} }

  # run the block with a distinct random or specified mutation_id
  def mutation(mutation_id = Random.uuid)
    PaperTrail.request(controller_info: {mutation_id: mutation_id}) { yield }
  end

  def terminate(role, terminate_on: Date.current.yesterday, **opts)
    role = roles(role) if role.is_a?(Symbol)
    termination = Memberships::TerminateSacMembership.new(
      role,
      terminate_on:,
      termination_reason_id: termination_reasons(:deceased).id,
      **opts
    )
    expect(termination).to be_valid
    termination.save!
    role.reload
  end

  let!(:person) { Fabricate(:person) }
  let!(:role) {
    mutation do # ensure we have mutation_id distinct from the one of the subject
      Fabricate(Group::SektionsMitglieder::Mitglied.sti_name,
        person: person, group: groups(:bluemlisalp_mitglieder), start_on: 1.year.ago)
    end
  }

  subject { described_class.new(role) }

  describe "#initialize" do
    it "raises an ArgumentError if called without a membership role" do
      expect { described_class.new(nil) }
        .to raise_error(ArgumentError, "Must be called with a membership role")

      expect { described_class.new(roles(:abonnent_alpen)) }
        .to raise_error(ArgumentError, "Must be called with a membership role")
    end

    it "does not raise an ArgumentError if called with a Mitglied role" do
      expect { described_class.new(roles(:mitglied)) }.not_to raise_error
    end

    it "does not raise an ArgumentError if called with a MitgliedZusatzsektion role" do
      expect { described_class.new(roles(:mitglied_zweitsektion)) }.not_to raise_error
    end
  end

  describe "#mutation_id" do
    let(:role) { roles(:mitglied) }

    it "returns the mutation_id from version" do
      terminate(role)

      expect(subject.mutation_id).to eq(role.versions.last.mutation_id)
    end

    it "returns the mutation_id from version where terminated flag changed to true" do
      mutation("expected mutation id") do
        terminate(role)
      end

      mutation("not the one where terminated flag was set") do
        role.update!(start_on: 10.years.ago)
      end

      expect(subject.mutation_id).to eq("expected mutation id")
    end

    it "returns the mutation_id of the latest termination" do
      mutation("earlier termination") { terminate(role, terminate_on: Date.current.end_of_year) }
      mutation("role restored") { described_class.new(role).save! }
      mutation("latest termination") { terminate(role.reload) }

      expect(subject.mutation_id).to eq("latest termination")
    end

    it "returns nil if no version has terminated flag changed to true" do
      PaperTrail::Version.delete_all
      role.update!(end_on: 10.years.from_now)

      expect(subject.mutation_id).to be_nil
    end
  end

  describe "#updated_role_versions" do
    it "returns all updated versions of roles with matching mutation_id" do
      mutation("relevant mutations") do
        terminate(role)

        # update roles and random other model instances with  the same mutation_id
        roles(:familienmitglied_kind, :abonnent_alpen).each do |r|
          r.update!(end_on: 10.years.from_now)
        end
        people(:tourenchef).update!(language: "fr")
      end

      # update another role with an unrelated mutation_id
      mutation("unrelated mutations") do
        roles(:familienmitglied).update!(end_on: 10.years.from_now)
      end

      # make sure our setup is correct and mutation_id returns the expected value
      expect(subject.mutation_id).to eq("relevant mutations")

      # rubocop:todo Layout/LineLength
      expect(subject.updated_roles_versions).to all have_attributes(mutation_id: "relevant mutations")
      # rubocop:enable Layout/LineLength
      expect(subject.updated_roles_versions.map(&:reify)).to match_array [
        role, roles(:familienmitglied_kind), roles(:abonnent_alpen)
      ]
    end

    it "returns an empty array if mutation_id is nil" do
      mutation(nil) do # versions get created with blank mutation_id
        terminate(role)
        terminate(:familienmitglied)
      end

      expect(subject.updated_roles_versions).to be_empty
    end

    it "returns the first version with matching mutation_id when multiple exist" do
      mutation("multiple versions with same mutation id") do
        expect(role.versions).to have(1).item
        role.update!(end_on: 10.years.from_now)
        expect(role.versions).to have(2).item
        expected_version = role.versions.last

        role.update!(end_on: 20.years.from_now)
        terminate(role)
        expect(role.versions).to have(4).items

        expect(subject.updated_roles_versions).to eq [expected_version]
      end
    end
  end

  describe "#created_role_versions" do
    it "returns all versions of created roles with matching mutation_id" do
      mutation("relevant mutations") do
        # instant termination with data_retention_consent creates a BasicLogin role:
        terminate(role, data_retention_consent: true)
        # lets create another role with the same mutation_id:
        Group::ExterneKontakte::Kontakt.create!(
          person: role.person,
          group: groups(:externe_kontakte)
        )
      end

      expect(subject.created_roles_versions).to have(2).items
      expect(subject.created_roles_versions.map { _1.item&.class&.sti_name })
        .to contain_exactly(
          "Group::ExterneKontakte::Kontakt",
          "Group::AboBasicLogin::BasicLogin"
        )
    end
  end

  describe "#restored_roles" do
    it "returns the roles with their original values" do
      terminate(role)

      changed_role = roles(:familienmitglied_kind)
      original_attributes = changed_role.attributes
      changed_role.update!(
        start_on: 10.years.ago,
        end_on: 5.days.ago,
        label: "new label",
        group: groups(:bluemlisalp_ortsgruppe_ausserberg_mitglieder)
      )

      # make sure our setup is correct
      expect(subject.mutation_id).to eq(role.versions.last.mutation_id)
      expect(subject.restored_roles).to match_array [role, changed_role]

      restored_role = subject.restored_roles.find { _1 == changed_role }

      # paper_trail #reify is used behind-the-scenes and it clears the `updated_at` timestamp,
      # so we must ignore it here
      expect(restored_role.attributes.except("updated_at", "start_on"))
        .to eq original_attributes.except("updated_at", "start_on")
    end

    # rubocop:todo Layout/LineLength
    it "returns the role with its original values when role was updated multiple times in the same mutation" do
      # rubocop:enable Layout/LineLength
      role.update!(label: "original label")
      expect(role.versions).to have(2).item

      mutation("multiple versions with same mutation id") do
        role.update!(label: "fresh label")
        terminate(role)
        role.update!(label: "final label")
        expect(role.versions).to have(5).items

        expect(subject.restored_roles).to match_array [role]
        expect(subject.restored_roles.first.label).to eq "original label"
      end
    end

    it "returns the role with its original end_to if it was shorted in a later mutation" do
      original_end_on = role.end_on

      mutation { terminate(role, terminate_on: 1.day.ago) }
      mutation { role.update!(end_on: 1.week.ago) } # <- shorted after termination

      expect(subject.restored_roles).to match_array [role]
      restored_role = subject.restored_roles.find { _1 == role }
      expect(restored_role.end_on).to eq original_end_on
    end

    it "returns the role with the current end_on if it was extended in a later mutation" do
      extended_end_on = 10.years.from_now.to_date

      mutation { terminate(role, terminate_on: 1.day.ago) }
      mutation { role.update!(end_on: extended_end_on) } # <- extended after termination

      expect(subject.restored_roles).to match_array [role]
      expect(subject.restored_roles.first.end_on).to eq extended_end_on
    end

    it "returns the role with current start_on if it was changed in a later mutation" do
      new_start_on = 10.years.ago.to_date

      mutation { terminate(role, terminate_on: 1.day.ago) }
      mutation { role.update!(start_on: new_start_on) } # <- changed after termination

      expect(subject.restored_roles).to match_array [role]
      restored_role = subject.restored_roles.find { _1 == role }
      expect(restored_role.start_on).to eq new_start_on
    end
  end

  describe "#restored_people" do
    let(:role) { roles(:familienmitglied) }

    it "returns people with current attrs but original household_key" do
      original_household_key = role.person.household_key
      mitglied_original_language = role.person.language
      kind_original_birthday = roles(:familienmitglied_kind).person.birthday

      terminate(role) # terminates all family members roles

      role.person.update!(household_key: "familie_new_key", language: "fr")
      roles(:familienmitglied_kind).person.update!(
        household_key: "familie_new_key",
        birthday: 100.years.ago
      )

      expect(subject.restored_people)
        .to include role.person, roles(:familienmitglied_kind).person

      mitglied = subject.restored_people.find { _1 == role.person }
      expect(mitglied.household_key).to eq original_household_key
      expect(mitglied.language).not_to eq mitglied_original_language

      kind = subject.restored_people.find { _1 == roles(:familienmitglied_kind).person }
      expect(kind.household_key).to eq original_household_key
      expect(kind.birthday).not_to eq kind_original_birthday
    end

    it "reassigns the original sac_family_main_person" do
      expect(role.person).to be_sac_family_main_person
      terminate(role)
      expect(role.person).not_to be_sac_family_main_person

      restored_person = subject.restored_people.find { |p| p.id == role.person.id }
      expect(restored_person).to be_sac_family_main_person
    end
  end

  describe "#roles_to_destroy" do
    it "returns the roles created by the termination mutation" do
      other_created_role = nil
      mutation("relevant mutations") do
        # instant termination with data_retention_consent creates a BasicLogin role:
        terminate(role, data_retention_consent: true)
        # lets create another role with the same mutation_id:
        other_created_role = Group::ExterneKontakte::Kontakt.create!(
          person: role.person,
          group: groups(:externe_kontakte)
        )
      end

      expect(subject.roles_to_destroy).to have(2).items
      expect(subject.roles_to_destroy).to contain_exactly(
        other_created_role,
        be_a(Group::AboBasicLogin::BasicLogin)
      )
    end

    it "returns created roles with start_on in the future" do
      other_created_role = nil
      mutation("relevant mutations") do
        # termination with data_retention_consent in the future creates a BasicLogin role
        # with start_on in the future:
        terminate(role, data_retention_consent: true, terminate_on: Date.current.end_of_year)
        # lets create another role with the same mutation_id:
        other_created_role = Group::ExterneKontakte::Kontakt.create!(
          person: role.person,
          group: groups(:externe_kontakte)
        )
      end

      expect(subject.roles_to_destroy).to have(2).items
      expect(subject.roles_to_destroy).to contain_exactly(
        other_created_role,
        be_a(Group::AboBasicLogin::BasicLogin)
      )
    end
  end

  context "validations" do
    # make sure our setup is valid
    it "is valid" do
      terminate(role)
      expect(subject).to be_valid
    end

    describe "#mutation_id" do
      before { terminate(role) }

      it "is valid if mutation_id is present" do
        allow(subject).to receive(:mutation_id).and_return("some mutation id")
        expect(subject).to be_valid
      end

      it "is invalid if mutation_id is blank" do
        allow(subject).to receive(:mutation_id).and_return(nil)
        expect(subject).not_to be_valid
        expect(subject.errors.full_messages).to eq ["Mutation kann nicht gefunden werden"]
      end
    end

    describe "#validate_role_is_terminated" do
      it "is valid if role is terminated" do
        terminate(role)
        expect(subject).to be_valid
      end

      it "is invalid if role is not terminated" do
        expect(role).not_to be_terminated

        expect(subject).not_to be_valid
        expect(subject.errors.full_messages).to include "Rolle ist nicht gekündigt"
      end
    end

    describe "#validate_roles_unchanged" do
      it "is valid if roles are unchanged since termination" do
        mutation do
          role.update!(start_on: role.start_on - 1.day)
        end

        mutation do
          terminate(role) # <- termination is the latest mutation
        end

        expect(role.versions).to have(3).items
        expect(role.versions.last.changeset).to eq(
          "terminated" => [false, true],
          "termination_reason_id" => [nil, termination_reasons(:deceased).id],
          "end_on" => [Date.current.end_of_year, Date.current.yesterday]
        )

        expect(subject).to be_valid
      end

      it "is invalid if roles are changed since termination" do
        mutation do
          terminate(role)
        end

        mutation do
          role.update!(label: "new label") # <- mutation after termination
        end

        expect(role.versions).to have(3).items
        expect(role.versions.last.changeset.keys).not_to include("terminated")
        expect(subject).not_to be_valid
        expect(subject.errors.full_messages)
          # rubocop:todo Layout/LineLength
          .to eq ["SAC Blüemlisalp → Mitglieder: Mitglied (Stammsektion) (Einzel) von #{role.person} wurde seit der Kündigung verändert"]
        # rubocop:enable Layout/LineLength
      end
    end

    describe "#validate_restored_roles" do
      before { terminate(role) }

      it "is valid if restored roles are valid" do
        # the role will still be valid with the original validity
        expect(subject).to be_valid
      end

      it "is invalid if restored roles are invalid" do
        role.update_column(:end_on, 1.day.ago)

        # we create a Neuanmeldung role for the person valid from today. This causes the restored
        # role with the original validity to be invalid as it overlaps with the Neuanmeldung role.
        new_role = Group::SektionsNeuanmeldungenNv::Neuanmeldung.create!(
          person: role.person,
          group: groups(:bluemlisalp_ortsgruppe_ausserberg_neuanmeldungen_nv),
          start_on: Date.current
        )

        expect(subject).not_to be_valid
        expect(subject.errors.full_messages)
          # rubocop:todo Layout/LineLength
          .to eq ["SAC Blüemlisalp → Mitglieder: Mitglied (Stammsektion) (Einzel) von #{role.person}: Person hat bereits eine Neuanmeldung (von #{I18n.l(new_role.start_on)} bis )."]
        # rubocop:enable Layout/LineLength
      end
    end

    describe "#validate_household_keys_compatible" do
      let(:role) { roles(:familienmitglied) }

      it "is valid if current household keys are blank" do
        expect do
          # instant termination clears the household
          terminate(role)
        end.to change { role.person.reload.household_key }.to(nil)
        expect(subject).to be_valid
      end

      it "is valid if current household keys are same as restored" do
        travel_to(Time.zone.now.change(month: 6))

        expect do
          # future termination keeps the household intact
          terminate(role, terminate_on: Date.current.end_of_year)
        end.not_to change { role.person.reload.household_key }

        expect(subject).to be_valid
      end

      it "is invalid if current household keys are different from restored" do
        expect { terminate(role) }.to change { role.person.reload.household_key }.to(nil)

        # simulate that the person has joined another family in the meantime
        mutation { role.person.update!(household_key: "new-family") }

        expect(subject).not_to be_valid
        expect(subject.errors.full_messages)
          .to eq ["Tenzing Norgay wurde seit der Kündigung einer anderen Familie zugeordnet"]
      end
    end
  end

  describe "#save!" do
    it "raises an error if not valid" do
      allow(subject).to receive(:valid?).and_return(false)

      expect { subject.save! }.to raise_error.with_message(/Validation failed:/)
    end

    it "saves #restored_roles and #restored_people without validations" do
      new_person = Person.new
      new_role = Group::SektionsNeuanmeldungenNv::Neuanmeldung.new(
        person: people(:abonnent),
        group_id: 42,
        beitragskategorie: "dummy"
      )

      allow(subject).to receive(:valid?).and_return(true)
      allow(subject).to receive(:restored_roles).and_return([new_role])
      allow(subject).to receive(:restored_people).and_return([new_person])

      expect { subject.save! }
        .to change { Person.count }.by(1)
        .and change { Group::SektionsNeuanmeldungenNv::Neuanmeldung.count }.by(1)

      expect(new_person).to be_persisted
      expect(new_role).to be_persisted
    end

    it "destroys #roles_to_destroy" do
      # instant termination with data_retention_consent creates a BasicLogin role:
      expect { terminate(role, data_retention_consent: true) }
        .to change { Group::AboBasicLogin::BasicLogin.count }.by(1)
      created_role = Group::AboBasicLogin::BasicLogin.last
      expect(subject.roles_to_destroy).to contain_exactly created_role

      subject.save!

      expect { Role.unscoped.find(created_role.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "restores ehrenmitglied role ended by the termination" do
      membership_end_on = role.end_on
      ehrenmitglied = mutation do
        Fabricate(Group::SektionsMitglieder::Ehrenmitglied.sti_name, person:,
          group: groups(:bluemlisalp_mitglieder), start_on: role.start_on, end_on: membership_end_on)
      end
      terminate(role)

      expect { subject.save! }
        .to change { ehrenmitglied.reload.end_on }.from(Date.current.yesterday).to(membership_end_on)
    end

    it "restores ehrenmitglied role ended by leaving the zusatzsektion" do
      zusatzsektion_role, ehrenmitglied = mutation do
        [Group::SektionsMitglieder::MitgliedZusatzsektion, Group::SektionsMitglieder::Ehrenmitglied]
          .map do |type|
            Fabricate(type.sti_name, person:, group: groups(:matterhorn_mitglieder),
              start_on: role.start_on, end_on: role.end_on)
          end
      end
      Memberships::LeaveZusatzsektion.new(zusatzsektion_role, terminate_on: Date.current.yesterday,
        termination_reason_id: termination_reasons(:deceased).id).save!

      expect { described_class.new(zusatzsektion_role.reload).save! }
        .to change { ehrenmitglied.reload.end_on }.from(Date.current.yesterday).to(role.end_on)
    end

    context "for family membership" do
      let(:role) { familienmitglied }
      let(:person) { role.person }
      let(:familienmitglied) { roles(:familienmitglied) }
      let(:familienmitglied2) { roles(:familienmitglied2) }
      let(:familienmitglied_kind) { roles(:familienmitglied_kind) }

      it "saves restores role" do
        terminate(role)
        expect(role).to be_terminated
        subject.save!
        expect(role.reload).not_to be_terminated
      end

      it "saves restores family" do
        terminate(role)
        expect(role.person.household_key).to eq(nil)

        subject.save!
        expect(role.reload).not_to be_terminated
        expect(role.person.household_key).to eq "4242"
        expect(role.person.household.people).to match_array people(:familienmitglied, :familienmitglied2,
          :familienmitglied_kind)
      end

      it "creates missing people managers" do
        expect(role.person.manageds).to be_present
        terminate(role)
        expect(role.person.manageds).to be_empty

        subject.save!
        expect(role.reload.person.manageds).to be_present
      end

      context "non main family person" do
        let(:role) { familienmitglied2 }

        it "saves restore role, family and people managers" do
          terminate(role)
          subject.save!
          expect(role.reload).not_to be_terminated
          expect(role.person.household_key).to eq "4242"
          expect(role.person.household.people).to match_array people(:familienmitglied, :familienmitglied2,
            :familienmitglied_kind)
          expect(role.person.managers).to eq [familienmitglied.person]
        end

        describe "when dissolving household" do
          before { familienmitglied_kind.person.destroy }

          it "cannot restore" do
            terminate(role)
            expect(subject).not_to be_valid
            expect(subject.errors.full_messages).to match_array(
              [
                "SAC Matterhorn → Mitglieder: Mitglied (Zusatzsektion) (Familie) von Frieda Norgay: " \
                "In einer Familienmitgliedschaft muss ein Rechnungsempfänger definiert sein.",
                "SAC Blüemlisalp → Mitglieder: Mitglied (Stammsektion) (Familie) von Frieda Norgay: " \
                "In einer Familienmitgliedschaft muss ein Rechnungsempfänger definiert sein."
              ]
            )
          end
        end
      end
    end
  end
end
