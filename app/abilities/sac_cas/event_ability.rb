# frozen_string_literal: true

#  Copyright (c) 2024-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

module SacCas::EventAbility
  extend ActiveSupport::Concern
  include SacCas::AbilityDsl::Constraints::Event

  prepended do # rubocop:todo Metrics/BlockLength
    on(Event) do # rubocop:todo Metrics/BlockLength
      general(:show).if_published_or_privileged

      permission(:any)
        .may(:manage_attachments, :index_full_participations)
        .for_participations_full_events

      permission(:group_full).may(:index_full_participations).in_same_group
      permission(:group_full).may(:create_tags).none
      permission(:group_and_below_full).may(:index_full_participations).in_same_group_or_below
      permission(:group_and_below_full).may(:create_tags).none
      permission(:layer_full).may(:index_full_participations).in_same_layer
      permission(:layer_and_below_full).may(:index_full_participations).in_same_layer_or_below

      permission(:layer_events_full)
        .may(:index_participations, :index_full_participations, :qualifications_read, :show)
        .in_same_layer_group
      permission(:layer_events_full)
        .may(:create,
          :update,
          :destroy,
          :application_market,
          :qualify,
          :create_tags,
          :assign_tags,
          :manage_attachments)
        .in_same_layer_group_if_active

      permission(:layer_created_events_full)
        .may(:create)
        .in_tourenleiter_sektion
      permission(:layer_created_events_full)
        .may(:update,
          :assign_tags,
          :manage_attachments,
          :index_participations,
          :index_full_participations,
          :application_market)
        .in_tourenleiter_sektion_for_own
    end

    on(Event::Course) do
      general(:show).if_published_or_privileged
    end

    on(Event::Tour) do
      class_side(:list_available).everybody
      general(:show).if_published_or_privileged

      permission(:any)
        .may(:show, :update)
        .for_assigned_freigabe_komitee

      permission(:any)
        .may(:application_market, :index_participations, :index_full_participations)
        .for_tour_leadership
    end
  end

  def for_assigned_freigabe_komitee
    pruefer_group_ids = pruefer_roles.map(&:group_id)
    pruefer_group_ids.present? && assigned_freigabe_komitee_ids.intersect?(pruefer_group_ids)
  end

  def if_published_or_privileged
    !event.unpublished? ||
      for_leaded_events ||
      in_same_layer_with_events_full ||
      in_same_layer_or_below_as_admin_or_pruefer
  end

  private

  def in_same_layer_with_events_full
    layer_ids = user_context.permission_layer_ids(:layer_events_full) +
      user_context.permission_layer_ids(:layer_created_events_full)
    contains_any?(layer_ids, event.groups.map(&:layer_group_id))
  end

  def in_same_layer_or_below_as_admin_or_pruefer
    layer_ids = user_context.permission_layer_ids(:layer_and_below_full) +
      user_context.permission_layer_ids(:layer_and_below_read) +
      pruefer_roles.map { |role| role.group.layer_group_id }
    layer_ids.present? &&
      contains_any?(layer_ids, event.groups.flat_map(&:layer_hierarchy).map(&:id))
  end

  def pruefer_roles
    user.roles.select { |role| role.is_a?(Group::FreigabeKomitee::Pruefer) }
  end

  def assigned_freigabe_komitee_ids
    Event::ApprovalCommissionResponsibility
      .where(activity_id: find_main(:activities))
      .where(target_group_id: find_main(:target_groups))
      .where(sektion_id: relevant_group_ids)
      .where(subito: subject.subito)
      .distinct
      .pluck(:freigabe_komitee_id)
  end

  def find_main(assoc)
    subject.send(assoc).select("COALESCE(parent_id, id)")
  end

  # Identifies all groups responsible for commission approval.
  # Includes groups directly associated with the event (Sektion and Ortsgruppe)
  # and inherits responsibilities from the parent Sektion if the event is at the Ortsgruppe level.
  def relevant_group_ids
    subject.groups.map do |group|
      case group
      when Group::Sektion then [group.id]
      when Group::Ortsgruppe then [group.id, group.parent_id]
      end.flatten
    end
  end
end
