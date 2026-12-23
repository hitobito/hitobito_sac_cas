# frozen_string_literal: true

#  Copyright (c) 2024-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

#  id                               :integer          not null, primary key
#  accommodation                    :string(255)      default("no_overnight"), not null
#  annual                           :boolean          default(TRUE), not null
#  applicant_count                  :integer          default(0)
#  application_closing_at           :date
#  application_conditions           :text(65535)
#  application_opening_at           :date
#  applications_cancelable          :boolean          default(FALSE), not null
#  cost                             :string(255)
#  description                      :text(65535)
#  display_booking_info             :boolean          default(TRUE), not null
#  external_applications            :boolean          default(FALSE)
#  globally_visible                 :boolean
#  hidden_contact_attrs             :text(65535)
#  language                         :string(255)
#  link_leaders                     :string(255)
#  link_external_site               :string(255)
#  link_participants                :string(255)
#  link_survey                      :string(255)
#  location                         :text(65535)
#  minimum_participants             :integer
#  maximum_participants             :integer
#  minimum_age                      :integer
#  maximum_age                      :integer
#  ideal_class_size                 :integer
#  maximum_class_size               :integer
#  motto                            :string(255)
#  name                             :string(255)
#  notify_contact_on_participations :boolean          default(FALSE), not null
#  number                           :string(255)
#  participant_count                :integer          default(0)
#  participations_visible           :boolean          default(FALSE), not null
#  priorization                     :boolean          default(FALSE), not null
#  required_contact_attrs           :text(65535)
#  requires_approval                :boolean          default(FALSE), not null
#  reserve_accommodation            :boolean          default(TRUE), not null
#  season                           :string(255)
#  shared_access_token              :string(255)
#  signature                        :boolean
#  signature_confirmation           :boolean
#  signature_confirmation_text      :string(255)
#  start_point_of_time              :string(255)
#  state                            :string(60)
#  survey_auto_send                 :boolean          default(TRUE), not null
#  survey_hero_collector_key        :string
#  survey_hero_survey_key           :string
#  teamer_count                     :integer          default(0)
#  tentative_applications           :boolean          default(FALSE), not null
#  training_days                    :decimal(5, 2)
#  type                             :string(255)
#  waiting_list                     :boolean          default(TRUE), not null
#  created_at                       :datetime
#  updated_at                       :datetime
#  application_contact_id           :integer
#  contact_id                       :integer
#  cost_center_id                   :bigint
#  cost_unit_id                     :bigint
#  creator_id                       :integer
#  kind_id                          :integer
#  updater_id                       :integer
#
# Indexes
#
#  index_events_on_kind_id  (kind_id)
#  index_events_on_cost_center_id       (cost_center_id)
#  index_events_on_cost_unit_id         (cost_unit_id)
#  index_events_on_kind_id              (kind_id)
#  index_events_on_shared_access_token  (shared_access_token)

module SacCas::Event
  extend ActiveSupport::Concern

  prepended do
    class_attribute :unpublished_states, default: []

    self.manually_sendable_participant_mails = []
    self.manually_sendable_leader_mails = []

    self.possible_contact_attrs = [:first_name, :last_name, :email, :address_care_of, :street,
      :housenumber, :postbox, :zip_code, :town, :country, :gender, :birthday,
      :phone_number_mobile, :phone_number_landline]
    self.mandatory_contact_attrs = [:email, :first_name, :last_name, :birthday, :street,
      :housenumber, :zip_code, :town, :country]
    self.profile_only_contact_attrs = [:first_name, :last_name, :email]

    self.used_attributes += [
      :internal_comment
    ]
    self.used_attributes -= [
      :required_contact_attrs,
      :hidden_contact_attrs
    ]

    # all translated attributes must be configured on the main event class,
    # even if they are only used in a specific subclass
    translates :brief_description, :specialities, :similar_tours, :program,
      :alternative_route, :additional_info, :price_description

    validates :training_days,
      numericality: {less_than_or_equal_to: :total_duration_days, allow_nil: true}, if: -> {
        dates.all?(&:valid?)
      }

    has_many :cached_leaders, class_name: "Event::CachedLeader", dependent: :delete_all
  end

  module ClassMethods
    def receiving_reminders = where.not(state: [:closed, :canceled])

    def leader_roles
      role_types.select { |role| role.kind == :leader }
    end
  end

  def total_duration_days
    dates.sum { _1.duration.days }
  end

  def states?
    is_a?(Events::State)
  end

  def tour?
    is_a?(Event::Tour)
  end

  def unpublished?
    unpublished_states.include?(state)
  end

  def agenda_status # rubocop:disable Metrics/CyclomaticComplexity
    if application_opening_at.present? && Time.zone.today < application_opening_at
      :published
    elsif application_period_open?
      agenda_application_status
    else
      :application_closed
    end
  end

  def agenda_application_status
    if places_available? || !display_booking_info?
      :application_open
    else
      :application_waiting
    end
  end

  def needs_emergency_contact?
    (course? && !kind.kind_category.j_s_course) || tour?
  end

  def update_cached_leaders
    Event::CachedLeader.backfill_event(self)
  end
end
