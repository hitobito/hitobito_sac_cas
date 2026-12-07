# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Event::Tours::ReportsController do
  let(:group) { groups(:bluemlisalp) }
  let(:event) { events(:section_tour) }
  let!(:participation) do
    Fabricate(Event::Role::Participant.name.to_sym,
      participation: Fabricate(:event_participation, participant: people(:mitglied), event: event)).participation
  end
  let(:params) { {group_id: group.id, event_id: event.id} }
  let(:finance_person) do
    Fabricate(Group::SektionsFunktionaere::Finanzen.sti_name,
      group: groups(:bluemlisalp_funktionaere)).person
  end

  before do
    allow_any_instance_of(Event::Tour).to receive(:reportable?).and_return(true)
    sign_in(person)
  end

  describe "GET#edit" do
    context "as mitglied" do
      let(:person) { people(:mitglied) }

      it "is unauthorized" do
        expect { get :edit, params: params }.to raise_error(CanCan::AccessDenied)
      end
    end

    context "as finanzen" do
      let(:person) { finance_person }

      it "renders edit form" do
        get :edit, params: params

        expect(response).to be_successful
      end
    end

    context "as admin" do
      let(:person) { people(:admin) }

      it "renders edit form" do
        get :edit, params: params

        expect(response).to be_successful
      end

      it "is unauthorized when event is not reportable" do
        allow_any_instance_of(Event::Tour).to receive(:reportable?).and_return(false)

        expect { get :edit, params: params }.to raise_error(CanCan::AccessDenied)
      end
    end
  end

  describe "PUT#update" do
    context "as mitglied" do
      let(:person) { people(:mitglied) }

      it "is unauthorized" do
        expect { put :update, params: params }.to raise_error(CanCan::AccessDenied)
      end
    end

    context "as finanzen" do
      let(:person) { finance_person }
      let(:report) { event.report }

      before do
        report.update_columns(submitted_at: 2.days.ago, submitter_id: people(:admin).id,
          approved_at: 1.day.ago, approver_id: people(:admin).id)
      end

      it "records payout of approved report" do
        put :update, params: params.merge(event_tour_report_form: {status_action: "forward"})

        expect(response).to redirect_to(group_event_path(group, event))
        expect(report.reload.paid_at).to be_present
        expect(report.payer_id).to eq person.id
      end

      it "rejects payout of approved report" do
        put :update, params: params.merge(event_tour_report_form: {status_action: "reject"})

        expect(response).to redirect_to(group_event_path(group, event))
        expect(report.reload.approved_at).to be_nil
        expect(report.approver_id).to be_nil
      end
    end

    context "as finanzen of other section" do
      let(:person) do
        Fabricate(Group::SektionsFunktionaere::Finanzen.sti_name,
          group: groups(:matterhorn_funktionaere)).person
      end

      it "is unauthorized" do
        expect { put :update, params: params }.to raise_error(CanCan::AccessDenied)
      end
    end

    context "as admin" do
      let(:person) { people(:admin) }

      it "updates the report and redirects to event show" do
        put :update, params: params.merge(
          event_tour_report_form: {
            remarks: "I have an opinion",
            review: "My opinion is more important than yours"
          }
        )

        report = event.report.reload

        expect(flash[:notice]).to eq "Tourenrapport wurde erfolgreich aktualisiert"
        expect(response).to redirect_to(group_event_path(group, event))
        expect(report.remarks).to eq "I have an opinion"
        expect(report.review).to eq "My opinion is more important than yours"
      end

      it "updates participation states" do
        put :update, params: params.merge(
          event_tour_report_form: {
            participations_attributes: {
              "#{participation.id}": {
                state: "attended"
              }
            }
          }
        )

        expect(participation.reload.state).to eq "attended"
      end

      it "updates revenues" do
        put :update, params: params.merge(
          event_tour_report_form: {
            revenues_attributes: {
              "0" => {
                id: event_costs(:participation_fee).id,
                description: "We made moneyyyyyyy",
                count: "5",
                amount: "100"
              }
            }
          }
        )

        expect(event_costs(:participation_fee).reload.description).to eq "We made moneyyyyyyy"
      end

      it "updates expenses" do
        put :update, params: params.merge(
          event_tour_report_form: {
            expenses_attributes: {
              "0" => {
                id: event_costs(:transport).id,
                description: "Spent it all again sadly...",
                count: "3",
                amount: "200"
              }
            }
          }
        )

        expect(event_costs(:transport).reload.description).to eq "Spent it all again sadly..."
      end

      it "updates receipts" do
        put :update, params: params.merge(
          event_tour_report_form: {
            receipts_attributes: {
              "0" => {
                id: event_cost_receipts(:tankstelle).id,
                description: "At least we have a receipt for it"
              }
            }
          }
        )

        expect(event_cost_receipts(:tankstelle).reload.description).to eq "At least we have a receipt for it"
      end

      it "returns unprocessable_content when updating invalid state" do
        participation.update_columns(state: "canceled")

        put :update, params: params.merge(
          event_tour_report_form: {
            participations_attributes: {
              "#{participation.id}": {
                state: "attended"
              }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_content)
        expect(participation.reload.state).to eq "canceled"
      end

      it "is unauthorized when event is not reportable" do
        allow_any_instance_of(Event::Tour).to receive(:reportable?).and_return(false)

        expect { put :update, params: params }.to raise_error(CanCan::AccessDenied)
      end

      it "forwards report when sending status_action forward" do
        recipient = people(:mitglied)

        put :update, params: params.merge(
          event_tour_report_form: {status_action: "forward", mail_recipient_id: recipient.id}
        )

        report = event.report.reload
        expect(report.submitted_at).to be_present
        expect(report.submitter_id).to eq person.id
      end

      it "returns unprocessable_content when forwarding from draft without recipient" do
        put :update, params: params.merge(
          event_tour_report_form: {status_action: "forward", mail_recipient_id: ""}
        )

        expect(response).to have_http_status(:unprocessable_content)
        expect(event.report.reload.submitted_at).to be_nil
      end
    end
  end
end
