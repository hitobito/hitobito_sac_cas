# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe Migrations::AttachExternalTrainingsToQualifications do
  subject(:migration) { described_class.new }

  let(:person) { people(:mitglied) }
  let(:ski_course) { event_kinds(:ski_course) }
  let(:ski_leader) { qualification_kinds(:ski_leader) }
  let(:snowboard_leader) { qualification_kinds(:snowboard_leader) }
  let(:today) { Date.new(2024, 3, 26) }

  before do
    travel_to(today)
    stub_const("#{described_class}::EVENT_KIND_SHORT_NAMES", %w[DMY])
    Event::KindQualificationKind.create!(event_kind: ski_course, qualification_kind: ski_leader,
      category: :qualification, role: :participant)
  end

  def create_qualification(start_at, kind: ski_leader, qualified_at: nil)
    Fabricate(:qualification, person: person, qualification_kind: kind, start_at: start_at,
      qualified_at: qualified_at)
  end

  def create_external_training(finish_at, training_days: 2)
    Fabricate(:external_training_skip_issue_qualifications, person: person,
      event_kind: ski_course, start_at: finish_at, finish_at: finish_at,
      training_days: training_days)
  end

  def create_course_participation(finish_at, training_days: 2)
    course = Fabricate.build(:sac_course, kind: ski_course, training_days: training_days)
    course.dates.build(start_at: finish_at - (training_days - 1).days, finish_at: finish_at)
    course.save!
    Fabricate(:event_participation, event: course, participant: person, qualified: true)
  end

  def csv_rows(csv)
    CSV.parse(csv, headers: true).map(&:to_h)
  end

  describe "#migrate" do
    it "attaches six day external training ending on start of first qualification" do
      create_qualification(today - 1.year)

      expect { migration.migrate }.to change { person.external_trainings.count }.by(1)

      training = person.external_trainings.last
      expect(training.event_kind).to eq ski_course
      expect(training.start_at).to eq today - 1.year - 5.days
      expect(training.finish_at).to eq today - 1.year
      expect(training.training_days).to eq 6
    end

    it "keeps the first qualification and reports unchanged validity" do
      quali = create_qualification(today - 1.year)

      csv = migration.migrate

      expect(person.qualifications).to eq [quali]
      expect(csv_rows(csv)).to eq [{
        "Mitgliedernummer" => person.id.to_s,
        "Qualifikationsart" => ski_leader.label,
        "Erstqualifikation" => (today - 1.year).to_s,
        "Gültig bis vorher" => quali.finish_at.to_s,
        "Gültig bis nachher" => quali.finish_at.to_s,
        "Änderung" => "gleich",
        "Fehler" => nil
      }]
    end

    it "removes later qualification without supporting course and reports shortened validity" do
      create_qualification(today - 2.years)
      later = create_qualification(today - 6.months, qualified_at: today - 6.months)

      csv = migration.migrate

      expect(person.qualifications.pluck(:start_at)).to eq [today - 2.years]
      expect(csv_rows(csv).first).to include(
        "Gültig bis vorher" => later.finish_at.to_s,
        "Änderung" => "verkürzt"
      )
    end

    it "ignores qualification with qualifying course on or before its start" do
      create_course_participation(today - 1.year)
      create_qualification(today - 1.year, qualified_at: today - 1.year)

      expect { migration.migrate }.not_to change { ExternalTraining.count }
    end

    it "ignores qualification with qualifying external training on or before its start" do
      create_external_training(today - 13.months)
      create_qualification(today - 1.year)

      expect { migration.migrate }.not_to change { ExternalTraining.count }
    end

    it "ignores qualification which is no longer reactivateable" do
      create_qualification(today - 10.years)

      expect { migration.migrate }.not_to change { ExternalTraining.count }
    end

    it "ignores qualification of unmapped kind" do
      create_qualification(today - 1.year, kind: snowboard_leader)

      expect { migration.migrate }.not_to change { ExternalTraining.count }
    end

    it "persists nothing in dry run but reports changes" do
      create_qualification(today - 2.years)
      create_qualification(today - 6.months, qualified_at: today - 6.months)

      csv = nil
      expect { csv = described_class.new(dry_run: true).migrate }
        .not_to change { [ExternalTraining.count, Qualification.count] }
      expect(csv_rows(csv).first).to include("Änderung" => "verkürzt")
    end

    it "fails if event kind does not qualify for exactly one qualification kind" do
      Event::KindQualificationKind.create!(event_kind: ski_course,
        qualification_kind: snowboard_leader, category: :qualification, role: :participant)

      expect { migration.migrate }.to raise_error(/DMY/)
    end
  end

  describe "#list_unmapped_qualifications" do
    it "lists first qualification of unmapped kind without qualifying course" do
      create_qualification(today - 1.year, kind: snowboard_leader)
      create_qualification(today - 1.year)

      expect(csv_rows(migration.list_unmapped_qualifications)).to eq [{
        "Mitgliedernummer" => person.id.to_s,
        "Qualifikationsart" => snowboard_leader.label,
        "Erstqualifikation" => (today - 1.year).to_s
      }]
    end
  end

  describe "#list_short_course_qualifications" do
    it "lists first qualification whose qualifying course has too few training days" do
      create_external_training(today - 13.months, training_days: 1)
      create_qualification(today - 1.year)

      expect(csv_rows(migration.list_short_course_qualifications)).to eq [{
        "Mitgliedernummer" => person.id.to_s,
        "Qualifikationsart" => ski_leader.label,
        "Erstqualifikation" => (today - 1.year).to_s,
        "Kurstage" => "1.0"
      }]
    end

    it "does not list first qualification whose qualifying course has enough training days" do
      create_course_participation(today - 1.year, training_days: 2)
      create_qualification(today - 1.year)

      expect(csv_rows(migration.list_short_course_qualifications)).to be_empty
    end
  end
end
