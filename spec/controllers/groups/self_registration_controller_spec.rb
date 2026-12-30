# frozen_string_literal: true

#  Copyright (c) 2023-2025, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Groups::SelfRegistrationController do
  let(:group) { groups(:bluemlisalp_neuanmeldungen_sektion) }

  def wizard_params(step: 0, **attrs)
    {
      group_id: group.id,
      step: step
    }.merge(wizards_signup_sektion_wizard: attrs)
  end

  describe "completing wizard" do
    let(:required_params) {
      wizard_params(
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
        cornercard_fields: {},
        summary_fields: {
          statutes: true,
          contribution_regulations: true,
          data_protection: true
        }
      )
    }

    context "anonymous" do
      before { Settings.cornercard.config = {enabled: true} }
      after { Settings.cornercard.config = nil }

      it "redirects to login" do
        post :create, params: required_params.merge(step: 5)
        expect(response).to redirect_to new_person_session_path
        expect(flash[:notice]).to eq "Du hast Dich erfolgreich registriert. " \
        "Du erhältst in Kürze eine E-Mail mit der Anleitung, " \
        "wie Du Deinen Account freischalten kannst."
      end

      context "with the id of an existing person" do
        let(:victim) { people(:abonnent) }

        it "rejects it for the main person" do
          required_params[:wizards_signup_sektion_wizard][:person_fields][:id] = victim.id

          expect { post :create, params: required_params.merge(step: 5) }
            .to raise_error(ActiveModel::UnknownAttributeError)
            .and not_change { victim.reload.attributes }
          expect(victim.roles.where(group:)).not_to exist
        end

        it "rejects it for a family member" do
          required_params[:wizards_signup_sektion_wizard][:family_fields] = {
            members_attributes: {
              "0" => {id: victim.id, gender: "m", first_name: "Maxi", last_name: "Muster",
                      birthday: 12.years.ago.beginning_of_year.to_date.to_s}
            }
          }

          expect { post :create, params: required_params.merge(step: 5) }
            .to raise_error(ActiveModel::UnknownAttributeError)
            .and not_change { victim.reload.attributes }
          expect(victim.roles.where(group:)).not_to exist
        end
      end
    end

    context "when logged in" do
      let(:user) { people(:abonnent) }

      before { sign_in(user) }
      before { Settings.cornercard.config = {enabled: true} }
      after { Settings.cornercard.config = nil }

      shared_examples "wizard completion redirects" do
        it "redirects to history_group_person_path" do
          user.roles.update_all(end_on: 1.week.ago)

          post :create, params: required_params.merge(step: 4)

          expect(response).to redirect_to history_group_person_path(user.primary_group, user)
          expect(flash[:notice]).to eq "Deine Anmeldung wurde erfolgreich gespeichert."
        end

        it "redirects to completion_redirect_path param if present" do
          completion_redirect_path = "/wizard-completed-redirect"
          post :create, params: required_params.merge(step: 4, completion_redirect_path:)

          expect(response).to redirect_to completion_redirect_path
        end
      end

      context "with active role" do
        before { expect(user.roles).to be_present }

        it_behaves_like "wizard completion redirects"
      end

      context "without active role" do
        before { user.roles.update_all(end_on: 1.week.ago) }

        it_behaves_like "wizard completion redirects"
      end
    end
  end

  describe "redirection messages" do
    let(:person) { people(:mitglied) }

    before do
      sign_in(person)
      get :show, params: {group_id: group.id}
    end

    context "for signup wizard" do
      it "shows the correct message" do
        expect(flash[:notice]).to eq "Du besitzt bereits eine SAC-Mitgliedschaft. " \
        "Wenn du diese anpassen möchtest, kontaktiere bitte die SAC-Geschäftsstelle."
      end
    end

    context "for abo wizard" do
      let(:person) { people(:abonnent) }
      let(:group) do
        groups(:abo_die_alpen).tap do |group|
          group.update!(self_registration_role_type: group.role_types.first)
        end
      end

      it "shows the correct message" do
        expect(flash[:notice]).to eq "Du bist bereits Empfänger von diesem Magazin. " \
        "Daher kannst du das Magazin kein zweites mal bestellen."
      end
    end

    context "for touren portal wizard" do
      let(:group) do
        Fabricate.build(Group::AboTourenPortal.sti_name, parent: groups(:abos)).tap do |group|
          group.self_registration_role_type = Group::AboTourenPortal::Abonnent.sti_name
          group.save!
          Group::AboTourenPortal::Neuanmeldung.create!(person:, group:) # create role for person
        end
      end

      it "shows the correct message" do
        expect(flash[:notice]).to eq "Du bist bereits Mitglied im SAC-Tourenportal. " \
        "Daher kannst du keine weitere Mitgliedschaft erstellen."
      end
    end

    context "for basic login wizard" do
      let(:group) { Group::AboBasicLogin.first }

      it "shows the correct message" do
        expect(flash[:notice]).to eq "Du hast bereits ein Login. " \
        "Daher kannst du kein neues SAC/CAS Login erstellen."
      end
    end
  end

  context "without email" do
    it "redirects to login page" do
      Person.create!(first_name: "noemail")
      post :create, params: wizard_params
      expect(response).to render_template(:show)
    end
  end

  context "with existing email" do
    let(:admin) { people(:admin) }

    it "redirects to login page" do
      post :create, params: wizard_params(main_email_field: {email: admin.email})
      expect(response).to redirect_to(
        new_person_session_path(person: {login_identity: admin.email})
      )

      expect(flash[:notice]).to eq "Es existiert bereits ein Login für diese E-Mail. " \
      "Melde dich hier an."
    end
  end

  context "when signed in" do
    before { sign_in(person) }

    context "with existing membership" do
      let(:person) { people(:mitglied) }

      it "redirects to memberships tab with a flash message" do
        get :show, params: wizard_params

        expect(response).to redirect_to(history_group_person_path(
          group_id: person.primary_group_id, id: person.id
        ))
        expect(flash[:notice]).to eq "Du besitzt bereits eine SAC-Mitgliedschaft. " \
        "Wenn du diese anpassen möchtest, kontaktiere bitte die SAC-Geschäftsstelle."
      end
    end

    context "with existing family" do
      let(:person) { people(:familienmitglied) }

      before { Role.where(id: roles(:familienmitglied).id).delete_all }

      it "redirects to memberships tab with a flash message" do
        get :show, params: wizard_params

        expect(response).to redirect_to(history_group_person_path(
          group_id: person.primary_group_id, id: person.id
        ))
        expect(flash[:notice]).to eq "Du bist einer Familie zugeordnet. " \
        "Kontaktiere bitte die SAC-Geschäftsstelle."
      end
    end

    context "without primary group id" do
      let(:person) { Fabricate(:person) }

      it "redirects to memberships tab layered under root group with a flash message" do
        allow_any_instance_of(Wizards::Signup::SektionWizard)
          .to receive(:member_or_applied?).and_return(true)
        get :show, params: wizard_params

        expect(response).to redirect_to(
          history_group_person_path(group_id: Group.root_id, id: person.id)
        )
        expect(flash[:notice]).to eq "Du besitzt bereits eine SAC-Mitgliedschaft. " \
         "Wenn du diese anpassen möchtest, kontaktiere bitte die SAC-Geschäftsstelle."
      end
    end
  end
end
