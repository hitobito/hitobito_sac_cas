# frozen_string_literal: true

#  Copyright (c) 2023, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Wizards::Signup::SektionWizard do
  let(:group) { groups(:bluemlisalp_neuanmeldungen_sektion) }
  let(:params) { {} }

  subject(:wizard) { build(required_attrs) }

  def build(params = required_attrs)
    described_class.new(group: group, current_step: @current_step.to_i, **params)
  end

  let(:required_attrs) {
    {
      main_email_field: {
        email: "max.muster@example.com"
      },
      person_fields: {
        gender: "_nil",
        first_name: "Max",
        last_name: "Muster",
        address_care_of: "c/o Musterleute",
        street: "Musterplatz",
        housenumber: "42",
        postbox: "Postfach 23",
        town: "Zurich",
        zip_code: "8000",
        birthday: "1.1.2000",
        country: "CH",
        phone_number: "+41 79 123 45 67"
      },
      various_fields: {},
      summary_fields: {
        statutes: true,
        contribution_regulations: true,
        data_protection: true
      }
    }
  }

  it "required attrs populate valid wizard" do
    expect(wizard).to be_valid
  end

  describe "validates steps" do
    it "is invalid when email is blank" do
      required_attrs[:main_email_field][:email] = ""
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.main_email_field).not_to be_valid
      expect(wizard.main_email_field.errors.full_messages).to eq ["E-Mail muss ausgefüllt werden"]
    end

    it "is invalid when on person_fields step and street is blank" do
      @current_step = 1
      required_attrs[:person_fields][:street] = nil
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.person_fields).not_to be_valid
      expect(wizard.person_fields.errors.full_messages).to eq ["Strasse muss ausgefüllt werden"]
    end

    it "is invalid when on family_fields step and gender or birthday is blank" do
      @current_step = 2
      required_attrs[:family_fields] = {
        members_attributes: [
          [0, {first_name: "Maxine", last_name: "Muster"}]
        ]
      }
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.family_fields).not_to be_valid
      expect(wizard.family_fields.members.first.errors.full_messages).to contain_exactly(
        "Geschlecht muss ausgefüllt werden",
        "Geburtsdatum muss ausgefüllt werden"
      )
    end

    it "is invalid when on family_fields step and resuses main person email" do
      @current_step = 2
      required_attrs[:family_fields] = {
        members_attributes: [
          [0, {gender: "w", first_name: "Maxine", last_name: "Muster", birthday: "1.1.2000",
               email: "max.muster@example.com", phone_number: "0791234567"}]
        ]
      }
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.family_fields).not_to be_valid
      expect(wizard.family_fields.members.first.errors.full_messages)
        .to eq ["E-Mail ist bereits vergeben. Die E-Mail muss eindeutig sein pro Person."]
    end

    it "is invalid when on family_fields step and uses existing email" do
      @current_step = 2
      required_attrs[:family_fields] = {
        members_attributes: [
          [0, {gender: "w", first_name: "Maxine", last_name: "Muster", birthday: "1.1.2000",
               email: "e.hillary@hitobito.example.com", phone_number: "0791234567"}]
        ]
      }
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.family_fields).not_to be_valid
      expect(wizard.family_fields.members.first.errors.full_messages)
        .to eq ["E-Mail ist bereits vergeben. Die E-Mail muss eindeutig sein pro Person."]
    end

    it "is invalid when on summary_fields step and data_protection is blank" do
      @current_step = 5
      required_attrs[:summary_fields] = {data_protection: nil}
      expect(wizard).not_to be_valid
      expect(wizard.errors).to be_empty
      expect(wizard.summary_fields).not_to be_valid
    end
  end

  describe "optional steps" do
    before { @current_step = 1 }
    before { Settings.cornercard.config = {enabled: true} }
    after { Settings.cornercard.config = nil }

    it "third step defaults to family_fields" do
      expect(wizard.step_at(2)).to be_instance_of(Wizards::Steps::Signup::Sektion::FamilyFields)
      expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::VariousFields)
      expect(wizard.step_at(4)).to be_instance_of(Wizards::Steps::Signup::Sektion::CornercardFields)
      expect(wizard.step_at(5)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
    end

    it "skips family_fields when person is not old enough" do
      required_attrs[:person_fields][:birthday] = 20.years.ago.to_date
      expect(wizard.step_at(2)).to be_instance_of(Wizards::Steps::Signup::Sektion::VariousFields)
      expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::CornercardFields)
      expect(wizard.step_at(4)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
      expect(wizard.step_at(5)).to be_nil
    end

    it "skips cornercard when person is under 18" do
      required_attrs[:person_fields][:birthday] = 17.years.ago.to_date
      expect(wizard.step_at(2)).to be_instance_of(Wizards::Steps::Signup::Sektion::VariousFields)
      expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
      expect(wizard.step_at(4)).to be_nil
    end

    it "shows cornercard when person is 18 or older" do
      required_attrs[:person_fields][:birthday] = 18.years.ago.to_date
      expect(wizard.step_at(2)).to be_instance_of(Wizards::Steps::Signup::Sektion::VariousFields)
      expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::CornercardFields)
      expect(wizard.step_at(4)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
    end

    it "skips cornercard when not configured" do
      required_attrs[:person_fields][:birthday] = 20.years.ago.to_date
      Settings.cornercard.config = nil
      expect(wizard.step_at(2)).to be_instance_of(Wizards::Steps::Signup::Sektion::VariousFields)
      expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
    end
  end

  describe "saving" do
    let(:max) { Person.find_by(email: "max.muster@example.com") }
    let(:maxi) { Person.find_by(first_name: "Maxi") }
    let(:maxine) { Person.find_by(first_name: "Maxine") }
    let(:newsletter) { mailing_lists(:newsletter) }

    before { @current_step = 3 }

    it "creates single person" do
      expect(wizard).to be_valid
      expect { wizard.save! }.to change { Person.count }.by(1)
        .and change { Role.count }.by(1)
      expect(max.roles.last.beitragskategorie).to eq "adult"
    end

    it "creates single person when skiping family step" do
      required_attrs[:person_fields][:birthday] = 20.years.ago.to_date
      expect(wizard).to be_valid
      expect { wizard.save! }.to change { Person.count }.by(1)
        .and change { Role.count }.by(1)
      expect(max.roles.last.beitragskategorie).to eq "youth"
    end

    it "creates multiple people and sets household key and address" do
      required_attrs[:family_fields] = {
        members_attributes: [
          [0,
            {gender: "w", first_name: "Maxine", last_name: "Muster",
             birthday: 42.years.ago.beginning_of_year.to_s, email: "maxine@example.com",
             phone_number: "0791234567"}],
          [1,
            {gender: "m", first_name: "Maxi", last_name: "Muster",
             birthday: 12.years.ago.beginning_of_year.to_s}]
        ]
      }
      expect(wizard).to be_valid
      expect { wizard.save! }
        .to change { Person.count }.by(3)
        .and change { Role.count }.by(3)
        .and change { PeopleManager.count }.by(2)
      expect(max.roles.last.beitragskategorie).to eq "family"
      expect(max.household_key).to be_present
      expect(maxi.household_key).to eq(max.household_key)
      expect(maxine.household_key).to eq(max.household_key)
      expect(maxi.roles.last.beitragskategorie).to eq "family"
      expect(maxine.roles.last.beitragskategorie).to eq "family"
      expect(maxi.address).to eq(max.address)
      expect(maxine.address).to eq(max.address)
      expect(max.sac_family_main_person).to be(true)
      expect(max.manageds).to match_array([maxi, maxine])
    end

    context "various fields" do
      before do
        required_attrs[:family_fields] = {
          members_attributes: [
            [1, {gender: "m", first_name: "Maxi", last_name: "Muster", birthday: "1.1.2012"}]
          ]
        }
      end

      it "sets self_registration_reason on all" do
        reason = Fabricate(:self_registration_reason)
        required_attrs[:various_fields][:self_registration_reason_id] = reason.id
        wizard.save!
        expect(max.self_registration_reason).to eq reason
        expect(maxi.self_registration_reason).to eq reason
      end
    end

    context "summary fields" do
      before do
        required_attrs[:family_fields] = {
          members_attributes: [
            [1, {gender: "m", first_name: "Maxi", last_name: "Muster", birthday: "1.1.2012"}]
          ]
        }
      end

      it "sets privacy_policy_accepted_at on all" do
        freeze_time
        required_attrs[:summary_fields][:sektion_statuten] = "1"
        wizard.save!
        expect(max.privacy_policy_accepted_at).to eq Time.zone.now
        expect(maxi.privacy_policy_accepted_at).to eq Time.zone.now
      end

      it "creates roles and newsletter subscription for all" do
        freeze_time
        required_attrs[:summary_fields][:newsletter] = "1"
        expect { wizard.save! }.to change { Role.count }.by(2)
        expect(max.subscriptions).to have(1).item
        expect(maxi.subscriptions).to have(1).items
        expect(mailing_lists(:newsletter).people).to match_array [max, maxi]
      end

      it "does not create newsletter subscription" do
        freeze_time
        required_attrs[:summary_fields][:newsletter] = "0"
        expect { wizard.save! }.to change { Role.count }.by(2)
        expect(max.subscriptions).to be_empty
        expect(maxi.subscriptions).to be_empty
        expect(mailing_lists(:newsletter).people).to be_empty
      end
    end

    context "cornercard upload" do
      before { Settings.cornercard.config = {enabled: true} }
      after { Settings.cornercard.config = nil }

      it "creates CornercardUpload for main person when ordered" do
        required_attrs[:cornercard_fields] = {card_application: true, consent_given: true, nationality: "DE"}
        expect { wizard.save! }.to change { CornercardUpload.count }.by(1)
        expect(max.cornercard_upload.nationality).to eq "DE"
      end

      it "does not create CornercardUpload when not ordered" do
        required_attrs[:cornercard_fields] = {card_application: false, consent_given: false}
        expect { wizard.save! }.not_to change { CornercardUpload.count }
      end

      it "does not create CornercardUpload when cornercard step is skipped (under 18)" do
        required_attrs[:person_fields][:birthday] = 17.years.ago.to_date
        @current_step = 3
        expect(wizard.step_at(3)).to be_instance_of(Wizards::Steps::Signup::Sektion::SummaryFields)
        expect { wizard.save! }.not_to change { CornercardUpload.count }
      end
    end

    context "self registration for logged in users" do
      let(:required_attrs) {
        {
          person_fields: {
            country: "CH",
            phone_number: "+41 79 123 45 67"
          },
          various_fields: {},
          summary_fields: {
            statutes: true,
            contribution_regulations: true,
            data_protection: true
          }
        }
      }

      let(:person) { people(:abonnent) }

      subject(:wizard) { build(required_attrs.merge(current_ability: Ability.new(person))) }

      it "skips the email step" do
        expect(wizard.step_at(0)).not_to be_instance_of(Wizards::Steps::Signup::MainEmailField)
        expect(wizard.step_at(0)).to be_instance_of(Wizards::Steps::Signup::Sektion::PersonFields)
        expect(wizard.email).to eq(person.email)
      end

      it "is valid if required fields are set" do
        expect(wizard).to be_valid
      end

      it "is invalid if required field is missing" do
        required_attrs[:person_fields].delete(:country)
        expect(wizard).not_to be_valid
        expect(wizard.person_fields.errors.full_messages).to eq ["Land muss ausgefüllt werden"]
      end

      it "saving creates role and updates person" do
        required_attrs[:person_fields][:first_name] = "Tester"
        expect(wizard).to be_valid
        expect { wizard.save! }.to change { person.roles.count }.by(1)
          .and change { person.reload.phone_numbers.count }.by(1)
          .and change { person.reload.first_name }.from("Magazina").to("Tester")
          .and change { person.reload.country }.from(nil).to("CH")
          .and not_change { Person.count }
          .and not_change {
                 person.reload.attributes.compact_blank.except(
                   *%w[primary_group_id country first_name updated_at data_quality]
                 )
               }
      end

      describe "family fields" do
        before { travel_to(Time.zone.local(2026, 1, 9, 14)) }

        it "hides fields if person is not yet 23" do
          person.birthday = Date.new(2005, 1, 10)
          expect(wizard.step_at(1)).to be_instance_of(
            Wizards::Steps::Signup::Sektion::VariousFields
          )
        end

        it "shows fields if person is 23" do
          person.birthday = Date.new(2003, 1, 1)
          expect(wizard.step_at(1)).to be_instance_of(
            Wizards::Steps::Signup::Sektion::FamilyFields
          )
        end

        it "shows fields if persisted person is too young but birthday changed to old enough" do
          person.birthday = 20.years.ago.to_date
          required_attrs[:person_fields][:birthday] = Date.new(2003, 1, 3)
          expect(wizard.step_at(1)).to be_instance_of(
            Wizards::Steps::Signup::Sektion::FamilyFields
          )
        end
      end
    end
  end
end
