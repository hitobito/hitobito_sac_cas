# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

# == Schema Information
#
# Table name: hut_offerings
#
#  id         :bigint           not null, primary key
#  parent_id  :bigint
#  key        :string           not null
#  order      :integer          not null
#  deleted_at :datetime
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_hut_offerings_on_key        (key) UNIQUE
#  index_hut_offerings_on_parent_id  (parent_id)
#

class HutOffering < ActiveRecord::Base
  include Paranoia::Globalized

  attr_readonly :parent_id

  has_paper_trail on: []

  translates :label

  belongs_to :parent, optional: true, class_name: name
  has_many :children,
    class_name: name,
    foreign_key: :parent_id,
    inverse_of: :parent,
    dependent: :restrict_with_error
  has_and_belongs_to_many :hut_infos, join_table: "hut_info_offerings"

  validates_by_schema
  validates :label, presence: true, uniqueness: {scope: :parent_id}
  validates :key, uniqueness: true, format: {with: /\A[a-z0-9_-]+\z/}
  validate :assert_parent_is_main

  scope :list, -> { includes(:translations).order(:order) }
  scope :main, -> { where(parent_id: nil) }
  # Pass the ids of the offerings assigned to a hut info to keep them selectable
  # even if they are soft deleted.
  scope :assignable, (lambda do |ids = []|
    without_deleted
      .or(where(id: ids))
      .or(where(id: where(id: ids).select(:parent_id)))
  end)

  def to_s(_format = :default)
    label
  end

  def main?
    parent_id.nil?
  end

  def destroy
    if children.without_deleted.exists?
      errors.add(:base, :has_children)
      false
    elsif hut_infos.exists? || children.with_deleted.exists?
      delete
    else
      really_destroy!
    end
  end

  private

  def assert_parent_is_main
    errors.add(:parent_id, :parent_is_not_main) if parent&.parent_id
  end
end
