# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

# == Schema Information
#
# Table name: hut_openings
#
#  id        :bigint           not null, primary key
#  january   :string           not null, default("no")
#  february  :string           not null, default("no")
#  march     :string           not null, default("no")
#  april     :string           not null, default("no")
#  may       :string           not null, default("no")
#  june      :string           not null, default("no")
#  july      :string           not null, default("no")
#  august    :string           not null, default("no")
#  september :string           not null, default("no")
#  october   :string           not null, default("no")
#  november  :string           not null, default("no")
#  december  :string           not null, default("no")
#

class HutOpening < ActiveRecord::Base
  include I18nEnums

  MONTHS = %w[january february march april may june
    july august september october november december].freeze
  STATES = %w[yes partial no].freeze

  has_one :attended_hut_info,
    class_name: "HutInfo",
    foreign_key: :opening_attended_id,
    inverse_of: :opening_attended,
    dependent: nil
  has_one :shelter_hut_info,
    class_name: "HutInfo",
    foreign_key: :opening_shelter_id,
    inverse_of: :opening_shelter,
    dependent: nil

  has_paper_trail on: [:update], meta: {
    main_id: ->(opening) { opening.hut_info&.group_id },
    main_type: Group.sti_name,
    item_label: ->(opening) { opening.to_s }
  }

  MONTHS.each do |month|
    i18n_enum month, STATES, i18n_prefix: "activerecord.attributes.hut_opening.values"
  end

  validates_by_schema

  def hut_info
    attended_hut_info || shelter_hut_info
  end

  def to_s
    HutInfo.human_attribute_name(attended_hut_info ? :opening_attended : :opening_shelter)
  end
end
