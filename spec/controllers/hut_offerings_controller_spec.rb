# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe HutOfferingsController do
  before { sign_in(people(:admin)) }

  let(:entry) { hut_offerings(:drinks) }
  let(:dom) { Capybara::Node::Simple.new(response.body) }

  render_views

  it "GET#index lists main entries with their children" do
    get :index

    expect(response).to be_ok
    expect(dom).to have_css "th", text: "Bezeichnung"
    expect(dom).to have_css "th", text: "Technischer Schlüssel"
    expect(dom).to have_css "th", text: "Sortierschlüssel"
    expect(dom).to have_css "th", text: "Angebote"
    expect(dom).to have_css "th", text: "Gelöscht"
    expect(dom).to have_css "td", text: "Gastronomie"
    expect(dom).to have_css "td", text: "Getränke"
    expect(dom).to have_css "tbody tr", count: 2
  end

  it "GET#index expands admin navigation and marks hut offerings active" do
    get :index

    expect(dom).to have_css "#admin-nav-group-main.show li.is-active a", text: "Hüttenangebote"
  end

  it "GET#new shows form with category" do
    get :new

    expect(response).to be_ok
    expect(dom).to have_css "#content select#hut_offering_parent_id"
  end

  it "GET#edit shows form without category" do
    get :edit, params: {id: entry.id}

    expect(response).to be_ok
    expect(dom).to have_css "#content input#hut_offering_label"
    expect(dom).not_to have_css "#content select#hut_offering_parent_id"
  end

  it "GET#show redirects to edit" do
    get :show, params: {id: entry.id}

    expect(response).to redirect_to(edit_hut_offering_path(entry))
  end

  it "POST#create creates new entry" do
    expect do
      post :create, params: {
        hut_offering: {
          label: "Vollpension",
          key: "full_board",
          order: 3,
          parent_id: hut_offerings(:gastronomy).id
        }
      }
    end.to change { HutOffering.count }.by(1)

    entry = HutOffering.find_by!(key: "full_board")
    expect(entry.label).to eq("Vollpension")
    expect(entry.order).to eq(3)
    expect(entry.parent).to eq(hut_offerings(:gastronomy))
  end

  it "PATCH#update updates entry but keeps parent" do
    patch :update, params: {id: entry.id, hut_offering: {label: "Getränkekarte", parent_id: nil}}

    expect(response).to redirect_to(hut_offerings_path(returning: true))
    entry.reload
    expect(entry.label).to eq("Getränkekarte")
    expect(entry.parent).to eq(hut_offerings(:gastronomy))
  end

  it "PATCH#update restores soft deleted entry" do
    entry.update_columns(deleted_at: Time.zone.now)

    patch :update, params: {id: entry.id, hut_offering: {label: "Getränke"}}

    expect(entry.reload.deleted_at).to be_nil
  end

  it "DELETE#destroy really destroys unused entry" do
    expect do
      delete :destroy, params: {id: entry.id}
    end.to change { HutOffering.with_deleted.count }.by(-1)

    expect(response).to redirect_to(hut_offerings_path(returning: true))
  end
end
