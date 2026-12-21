# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

class HutOfferingsController < SimpleCrudController
  self.permitted_attrs = [:label, :key, :order, :parent_id]

  self.sort_mappings = {
    label: "hut_offering_translations.label"
  }

  before_render_form :load_parents

  def show
    redirect_to edit_hut_offering_path(entry)
  end

  private

  def list_entries
    super.main.list.tap do |list|
      ActiveRecord::Associations::Preloader.new(
        records: list,
        associations: [:children],
        scope: HutOffering.list
      ).call
    end
  end

  def load_parents
    @parents = HutOffering.main.list.without_deleted
  end

  def parents # concerns the route parents, not the parent models
    @nestable_parents ||= load_fixed_parents + load_optional_parents
  end
end
