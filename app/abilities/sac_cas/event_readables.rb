# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

module SacCas::EventReadables
  PUBLISHABLE_EVENTS = [Event::Tour, Event::Course].freeze

  private

  def accessible_events
    return super if user.root?

    super.where(published_or_privileged_conditions.to_a)
  end

  def published_or_privileged_conditions
    OrCondition.new.tap do |condition|
      published_condition(condition)
      leaded_condition(condition)
      same_layer_with_events_full_condition(condition)
      layer_or_below_as_admin_or_pruefer_condition(condition)
    end
  end

  def published_condition(condition)
    clause = "(events.type IS DISTINCT FROM ? OR events.state NOT IN (?))"
    condition.or(Array.new(PUBLISHABLE_EVENTS.size, clause).join(" AND "),
      *PUBLISHABLE_EVENTS.flat_map { [_1.sti_name, _1.unpublished_states] })
  end

  def leaded_condition(condition)
    event_ids = user_context.events_with_permission(:event_full)
    condition.or("events.id IN (?)", event_ids) if event_ids.present?
  end

  def same_layer_with_events_full_condition(condition)
    layer_ids = user_context.permission_layer_ids(:layer_events_full) +
      user_context.permission_layer_ids(:layer_created_events_full)
    return if layer_ids.blank?

    condition.or("#{Group.quoted_table_name}.layer_group_id IN (?)", layer_ids)
  end

  def layer_or_below_as_admin_or_pruefer_condition(condition)
    layer_ids = user_context.permission_layer_ids(:layer_and_below_full) +
      user_context.permission_layer_ids(:layer_and_below_read) +
      pruefer_layer_ids
    return if layer_ids.blank?

    condition.or(Group.in_subtrees_of(Group.where(id: layer_ids).to_a))
  end

  def pruefer_layer_ids
    user.roles
      .select { |role| role.is_a?(Group::FreigabeKomitee::Pruefer) }
      .map { |role| role.group.layer_group_id }
  end
end
