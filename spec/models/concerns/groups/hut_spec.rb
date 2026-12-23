# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe Groups::Hut do
  let(:funktionaere) { groups(:bluemlisalp_funktionaere) }
  let(:root) { groups(:root) }

  {
    Group::Sektionshuette => -> { Group::Sektionshuetten.create!(parent: funktionaere) },
    Group::SektionsClubhuette => -> { Group::SektionsClubhuetten.create!(parent: funktionaere) },
    Group::SacCasClubhuette => -> { Group::SacCasClubhuetten.create!(parent: root) },
    Group::SacCasPrivathuette => -> { Group::SacCasPrivathuetten.create!(parent: root) }
  }.each do |hut_type, parent_builder|
    it "creates a hut info for a new #{hut_type.name}" do
      hut = hut_type.create!(parent: instance_exec(&parent_builder), name: "Testhütte")

      expect(hut.hut_info).to be_persisted
      expect(HutInfo.where(group_id: hut.id).count).to eq(1)
    end
  end

  [Group::Sektionshuetten,
    Group::SektionsClubhuetten,
    Group::SacCasClubhuetten,
    Group::SacCasPrivathuetten].each do |collection_type|
    it "does not give #{collection_type.name} a hut info" do
      expect(collection_type.new).not_to respond_to(:hut_info)
    end
  end
end
