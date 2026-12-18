#  Copyright (c) 2012-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe "event/participation_contact_datas/_fields.html.haml" do
  include FormatHelper

  let(:person) { people(:admin) }
  let(:event) { events(:top_course) }
  let(:participation_contact_data) {
    Event::ParticipationContactData.new(event, people(:mitglied))
  }
  let(:policy_finder) { double(:policy_finder, acceptance_needed?: true, all: []) }
  let(:form_builder) {
    StandardFormBuilder.new(:participation_contact_data, participation_contact_data, view, {})
  }

  before do
    allow(form_builder).to receive(:fields_for).and_return([])
    allow(view).to receive_messages(entry: participation_contact_data, phone_numbers: [],
      event: event)
    assign(:policy_finder, policy_finder)
  end

  let(:dom) {
    render locals: {f: form_builder}
    Capybara::Node::Simple.new(@rendered)
  }

  context "required fields" do
    context "for mitglied" do
      [:zip_code, :town, :country].each do |field|
        it "#{field} is rendered with required mark" do
          expect(dom).to have_css "label.required",
            text: participation_contact_data.class.human_attribute_name(field)
        end
      end

      it "street is rendered with required mark" do
        expect(dom).to have_css "label.required", text: "Strasse"
      end
    end

    context "for admin without stored profile values" do
      let(:participation_contact_data) {
        Event::ParticipationContactData.new(event, person)
      }

      before { person.update_columns(first_name: nil, last_name: nil, birthday: nil) }

      [:first_name, :last_name, :birthday].each do |field|
        it "#{field} is rendered with required mark" do
          expect(dom).to have_css "label.required",
            text: participation_contact_data.class.human_attribute_name(field)
        end
      end
    end
  end

  context "profile only fields" do
    let(:participation_contact_data) { Event::ParticipationContactData.new(event, person) }

    it "renders stored values read-only at the top" do
      [:first_name, :last_name, :email, :birthday].each do |field|
        expect(dom).not_to have_field "participation_contact_data[#{field}]"
        expect(dom).not_to have_css "label.required",
          text: participation_contact_data.class.human_attribute_name(field)
      end
      expect(dom).to have_css "dd", text: person.first_name
      expect(dom).to have_css "dd", text: person.email
      expect(dom).to have_text "Diese Angaben können nur auf der Profilseite geändert werden."
    end

    it "renders birthday field if blank in profile" do
      person.update_columns(birthday: nil)

      expect(dom).to have_field "participation_contact_data[birthday]"
    end

    context "for mitglied" do
      let(:participation_contact_data) {
        Event::ParticipationContactData.new(event, people(:mitglied))
      }

      it "renders name and email read-only but not the birthday" do
        expect(dom).to have_css "dd", text: people(:mitglied).first_name
        expect(dom).not_to have_css "dt", text: "Geburtsdatum"
        expect(dom).not_to have_field "participation_contact_data[birthday]"
      end
    end
  end

  context "emergency contacts" do
    it "renders the four fields for courses" do
      expect(dom).to have_field "participation_contact_data[emergency_contact_1_name]"
      expect(dom).to have_field "participation_contact_data[emergency_contact_1_phone]"
      expect(dom).to have_field "participation_contact_data[emergency_contact_2_name]"
      expect(dom).to have_field "participation_contact_data[emergency_contact_2_phone]"
    end

    it "marks only first emergency contact as required" do
      expect(dom).to have_css "label.required", text: "Notfallkontakt 1 Name"
      expect(dom).to have_css "label.required", text: "Notfallkontakt 1 Telefonnummer"
      expect(dom).not_to have_css "label.required", text: "Notfallkontakt 2 Name"
      expect(dom).not_to have_css "label.required", text: "Notfallkontakt 2 Telefonnummer"
    end

    it "renders privacy notice linking course terms for courses" do
      expect(dom).to have_text "ausschliesslich für Notfälle im Zusammenhang mit diesem Kurs"
      expect(dom).to have_link "AGB Ausbildung | Schweizer Alpen-Club SAC",
        href: "https://www.sac-cas.ch/de/meta/agb/ausbildung/"
    end

    it "renders privacy notice linking privacy policy for tours" do
      allow(view).to receive_messages(event: events(:section_tour))

      expect(dom).to have_text "ausschliesslich für Notfälle im Zusammenhang mit dieser Tour"
      expect(dom).to have_link "Datenschutzerklärung",
        href: "https://www.sac-cas.ch/de/meta/datenschutz"
      expect(dom).not_to have_link "AGB Ausbildung | Schweizer Alpen-Club SAC"
    end

    it "hides emergency contacts for events that are neither course nor tour" do
      allow(view).to receive_messages(event: events(:top_event))

      expect(dom).not_to have_field "participation_contact_data[emergency_contact_1_name]"
      expect(dom).not_to have_text "ausschliesslich für Notfälle"
    end
  end
end
