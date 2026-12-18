# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

require "spec_helper"

describe Events::Filter::CourseList do
  let(:course) { events(:top_course) }

  def entries(user)
    described_class.new(user.reload, list_all_courses: false).entries
  end

  it "lists published course for sektion mitglied" do
    expect(entries(people(:mitglied))).to include(course)
  end

  it "does not list created course for sektion mitglied" do
    course.update_columns(state: :created)

    expect(entries(people(:mitglied))).not_to include(course)
  end

  it "lists created course for geschaeftsstelle mitarbeiter lesend" do
    course.update_columns(state: :created)
    person = Fabricate(Group::Geschaeftsstelle::MitarbeiterLesend.sti_name,
      group: groups(:geschaeftsstelle)).person

    expect(entries(person)).to include(course)
  end
end
