# frozen_string_literal: true

#  Copyright (c) 2012-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Event::Qualifier do
  let(:ski_course) { event_kinds(:ski_course) }
  let(:ski_leader) { qualification_kinds(:ski_leader) }
  let(:person) { people(:mitglied) }
  let(:today) { Date.new(2024, 3, 26) }

  describe "prolonging" do
    let(:participation) { create_course_participation(start_at: today, training_days: 2) }

    subject(:qualifier) { described_class.for(participation) }

    before { create_qualification(today - 1.year) }

    it "does not issue if participation does not have sufficient actual_days" do
      participation.update!(actual_days: 1.5)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
      expect(start_dates).to eq [today - 1.year]
    end

    it "does issue if event has sufficient training days" do
      expect { qualifier.issue }.to change { person.qualifications.count }.by(1)
      expect(start_dates).to eq [today - 1.year, today]
      quali = person.qualifications.order(:start_at).last
      expect(quali.qualification_kind).to eq ski_leader
      expect(quali.origin).to eq participation.event.name
    end

    it "does issue if event combined with training has sufficient training days" do
      create_external_training(today - 5.months, training_days: 1)
      participation.event.update!(training_days: 1)
      participation.update!(actual_days: nil)
      expect { qualifier.issue }.to change { person.qualifications.count }.by(1)
      expect(start_dates).to eq [today - 1.year, today - 5.months]
    end

    # rubocop:todo Layout/LineLength
    it "does not issue if current and previous courses combined do not have sufficient training days" do
      # rubocop:enable Layout/LineLength
      create_external_training(today - 5.months, training_days: 1)
      participation.event.update!(training_days: 0.5)
      participation.update!(actual_days: nil)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
    end

    it "does not issue if current participation does not have sufficient actual days" do
      create_external_training(today - 5.months, training_days: 1)
      participation.update!(actual_days: 0.5)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
    end

    it "does not issue if previous participation does not have sufficient actual days" do
      create_course_participation(start_at: today - 5.months,
        training_days: 1).update!(actual_days: 0.5)
      participation.update!(actual_days: 1)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
    end

    it "does not issue if qualification date would be earlier than latest qualification" do
      create_external_training(today - 15.months, training_days: 1)
      participation.update!(actual_days: 1)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
      expect(start_dates).to eq [today - 1.year]
    end

    it "does not issue if training is after course qualification date" do
      create_external_training(today + 1.day, training_days: 1)
      participation.update!(actual_days: 1)
      expect { qualifier.issue }.not_to change { person.qualifications.count }
      expect(start_dates).to eq [today - 1.year]
    end
  end

  describe "recalculating later qualifications" do
    let(:participation) { create_course_participation(start_at: today - 1.year, training_days: 2) }

    subject(:qualifier) { described_class.for(participation) }

    before do
      create_qualification(today - 2.years)
      create_qualification(today - 6.months)
    end

    it "issues qualification and deletes later unsupported qualification" do
      expect(start_dates).to eq [today - 2.years, today - 6.months]
      qualifier.issue
      expect(start_dates).to eq [today - 2.years, today - 1.year]
    end

    it "revokes qualification and deletes later unsupported qualification" do
      create_qualification(today - 1.year)
      expect(start_dates).to eq [today - 2.years, today - 1.year, today - 6.months]
      qualifier.revoke
      expect(start_dates).to eq [today - 2.years]
    end
  end

  def start_dates
    person.qualifications.order(:start_at).pluck(:start_at)
  end

  def create_qualification(start_at, qualified_at = start_at)
    Fabricate(:qualification, person: person, qualification_kind: ski_leader, start_at: start_at,
      qualified_at: qualified_at)
  end

  def create_external_training(start_at, training_days:)
    Fabricate(:external_training_skip_issue_qualifications, {
      person: person,
      event_kind: ski_course,
      start_at: start_at,
      finish_at: start_at,
      training_days: training_days
    })
  end

  def create_course_participation(start_at:, training_days: nil)
    course = Fabricate.build(:course, kind: ski_course, training_days: training_days,
      number: "01-#{start_at}")
    course.dates.build(start_at: start_at - (training_days - 1).days, finish_at: start_at)
    course.save!
    Fabricate(:event_participation, event: course, participant: person)
  end
end
