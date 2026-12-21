# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

# == Schema Information
#
# Table name: hut_infos
#
#  id                  :bigint           not null, primary key
#  group_id            :bigint           not null
#  owner               :string
#  region              :string
#  lv95_x              :integer
#  lv95_y              :integer
#  lv03_x              :integer
#  lv03_y              :integer
#  wgs84_lat           :decimal(7, 5)
#  wgs84_long          :decimal(8, 5)
#  beds_attended       :integer
#  beds_shelter        :integer
#  tourism_key         :integer
#  ohrs_key            :integer
#  data_management_sac :boolean          not null, default(false)
#  insurance_discount  :boolean          not null, default(false)
#  opening_attended_id :bigint           not null
#  opening_shelter_id  :bigint           not null
#
# Indexes
#
#  index_hut_infos_on_group_id             (group_id) UNIQUE
#  index_hut_infos_on_opening_attended_id  (opening_attended_id)
#  index_hut_infos_on_opening_shelter_id   (opening_shelter_id)
#
# Foreign Keys
#
#  fk_rails_...  (group_id => groups.id)
#  fk_rails_...  (opening_attended_id => hut_openings.id)
#  fk_rails_...  (opening_shelter_id => hut_openings.id)
#

class HutInfo < ActiveRecord::Base
  include Globalized
  include I18nEnums

  REGIONS = %w[bern grisons west northeast jura ticino valais central].freeze

  translates :public_description

  has_paper_trail on: [:update],
    meta: {main_id: ->(info) { info.group_id }, main_type: Group.sti_name},
    skip: [:id, :group_id, :opening_attended_id, :opening_shelter_id] +
      translated_attribute_names +
      globalize_attribute_names

  translation_class.class_eval do
    has_paper_trail meta: {
      main_id: ->(translation) { translation.globalized_model.group_id },
      main_type: Group.sti_name
    }, skip: [:id, :hut_info_id, :locale, :created_at, :updated_at]

    def to_s
      locale.to_s
    end
  end

  belongs_to :group
  belongs_to :opening_attended,
    class_name: "HutOpening",
    autosave: true,
    dependent: :destroy,
    inverse_of: :attended_hut_info
  belongs_to :opening_shelter,
    class_name: "HutOpening",
    autosave: true,
    dependent: :destroy,
    inverse_of: :shelter_hut_info
  has_and_belongs_to_many :hut_offerings,
    join_table: "hut_info_offerings",
    after_add: :track_offering_addition,
    after_remove: :track_offering_removal

  attr_readonly :group_id, :opening_attended_id, :opening_shelter_id

  i18n_enum :region, REGIONS

  before_validation :build_openings, on: :create
  before_validation :derive_coordinates_from_lv95, if: -> { lv95_x_changed? || lv95_y_changed? }

  validates_by_schema
  validates :lv95_x, inclusion: {in: 2_000_000..2_999_999}, allow_nil: true
  validates :lv95_y, inclusion: {in: 1_000_000..1_999_999}, allow_nil: true
  validates :lv03_x, :lv03_y, inclusion: {in: 100_000..999_999}, allow_nil: true
  validate :assert_only_child_offerings

  def to_s
    self.class.model_name.human
  end

  private

  def build_openings
    build_opening_attended unless opening_attended
    build_opening_shelter unless opening_shelter
  end

  def derive_coordinates_from_lv95
    if lv95_x && lv95_y
      coordinates = SwissCoordinates.new(lv95_x, lv95_y)
      self.lv03_x, self.lv03_y = coordinates.lv03
      self.wgs84_lat, self.wgs84_long = coordinates.wgs84
    else
      self.lv03_x = self.lv03_y = self.wgs84_lat = self.wgs84_long = nil
    end
  end

  def assert_only_child_offerings
    errors.add(:hut_offerings, :must_be_child) if hut_offerings.any?(&:main?)
  end

  def track_offering_addition(offering)
    track_offering_change(offering, :create)
  end

  # The offering itself persists, only its assignment to this hut info is removed.
  def track_offering_removal(offering)
    track_offering_change(offering, :removed)
  end

  def track_offering_change(offering, event)
    return unless persisted?

    PaperTrail::Version.create!(main: group, item: offering, event: event,
      object: offering.to_yaml,
      object_changes: {"hut_offering_ids" => [[], hut_offering_ids]}.to_yaml)
  end
end
