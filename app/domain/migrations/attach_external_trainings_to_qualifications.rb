# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

module Migrations
  class AttachExternalTrainingsToQualifications
    EVENT_KIND_SHORT_NAMES = %w[X3000 X3010 X3020 X3100 X3200 X3210 X3300 X3400 X3410 X3420 X3430]
      .freeze
    TRAINING_DAYS = 6
    ROLE_KIND = Qualifications::HistoryRecalculator::ROLE_KIND

    QualifyingRecord = Data.define(:qualification_date, :training_days)

    def initialize(dry_run: false)
      @dry_run = dry_run
    end

    def migrate
      rows = []
      Qualification.transaction do
        PaperTrail.request(whodunnit: self.class.name) do
          unqualified_first_qualifications(event_kinds_by_qualification_kind.keys)
            .group_by(&:person).each do |person, qualifications|
              rows.concat(attach_trainings(person, qualifications.sort_by(&:start_at)))
            end
        end
        raise ActiveRecord::Rollback if @dry_run
      end
      changes_csv(rows)
    end

    def list_unmapped_qualifications
      unmapped_kind_ids = QualificationKind.where.not(validity: nil)
        .where.not(id: event_kinds_by_qualification_kind.keys).pluck(:id)
      CSV.generate do |csv|
        csv << %w[Mitgliedernummer Qualifikationsart Erstqualifikation]
        unqualified_first_qualifications(unmapped_kind_ids).each do |q|
          csv << [q.person_id, q.qualification_kind.label, q.start_at]
        end
      end
    end

    def list_short_course_qualifications
      CSV.generate do |csv|
        csv << %w[Mitgliedernummer Qualifikationsart Erstqualifikation Kurstage]
        first_qualifications(QualificationKind.where.not(validity: nil).pluck(:id)).each do |q|
          record = latest_qualifying_record(q)
          next unless short?(record, q.qualification_kind)

          csv << [q.person_id, q.qualification_kind.label, q.start_at, record.training_days.to_f]
        end
      end
    end

    private

    def attach_trainings(person, qualifications)
      before = validities(person)
      error = attach_trainings_or_error(qualifications)
      after = validities(person)

      qualifications.map do |q|
        kind_id = q.qualification_kind_id
        [person.id, q.qualification_kind.label, q.start_at, before[kind_id], after[kind_id],
          change(before[kind_id], after[kind_id]), error]
      end
    end

    def attach_trainings_or_error(qualifications)
      Qualification.transaction(requires_new: true) do
        qualifications.each { |q| attach_training(q) }
      end
      nil
    rescue ActiveRecord::RecordInvalid => e
      e.message
    end

    def attach_training(qualification)
      event_kind = event_kinds_by_qualification_kind.fetch(qualification.qualification_kind_id)
      qualification.update!(qualified_at: qualification.start_at)
      ExternalTraining.create!(
        person: qualification.person,
        event_kind: event_kind,
        name: event_kind.label,
        start_at: qualification.start_at - (TRAINING_DAYS - 1).days,
        finish_at: qualification.start_at,
        training_days: TRAINING_DAYS
      )
    end

    def validities(person)
      person.qualifications.group(:qualification_kind_id).maximum(:finish_at)
    end

    def change(before, after)
      if after.nil? then "entfernt"
      elsif after > before then "verlängert"
      elsif after == before then "gleich"
      else
        "verkürzt"
      end
    end

    def changes_csv(rows)
      CSV.generate do |csv|
        csv << ["Mitgliedernummer", "Qualifikationsart", "Erstqualifikation", "Gültig bis vorher",
          "Gültig bis nachher", "Änderung", "Fehler"]
        rows.each { |row| csv << row }
      end
    end

    def unqualified_first_qualifications(qualification_kind_ids)
      first_qualifications(qualification_kind_ids).reject { |q| latest_qualifying_record(q) }
    end

    def first_qualifications(qualification_kind_ids)
      Qualification
        .select("DISTINCT ON (qualifications.person_id, qualifications.qualification_kind_id) " \
          "qualifications.*")
        .where(qualification_kind_id: qualification_kind_ids)
        .where("(qualifications.person_id, qualifications.qualification_kind_id) IN (?)",
          Qualification.reactivateable.select(:person_id, :qualification_kind_id))
        .order(:person_id, :qualification_kind_id, :start_at)
        .includes(:person, qualification_kind: :translations)
        .to_a
    end

    def latest_qualifying_record(qualification)
      qualifying_records[[qualification.person_id, qualification.qualification_kind_id]]
        .select { |r| r.qualification_date <= qualification.start_at }
        .max_by(&:qualification_date)
    end

    def short?(record, qualification_kind)
      record && qualification_kind.required_training_days &&
        record.training_days.to_f < qualification_kind.required_training_days
    end

    def qualifying_records
      @qualifying_records ||= (qualifying_course_rows + qualifying_external_training_rows)
        .each_with_object(Hash.new { |h, k| h[k] = [] }) do |(person_id, kind_id, date, days), h|
          h[[person_id, kind_id]] << QualifyingRecord.new(date.to_date, days)
        end
    end

    def qualifying_course_rows
      Event::Participation
        .joins("INNER JOIN events ON events.id = event_participations.event_id")
        .joins("INNER JOIN event_kind_qualification_kinds ekqk " \
          "ON ekqk.event_kind_id = events.kind_id")
        .joins("INNER JOIN (SELECT event_id, MAX(COALESCE(finish_at, start_at)) AS qualified_at " \
          "FROM event_dates GROUP BY event_id) course_dates ON course_dates.event_id = events.id")
        .where(qualified: true, participant_type: Person.sti_name)
        .where(ekqk: {category: "qualification", role: ROLE_KIND})
        .pluck(:participant_id, "ekqk.qualification_kind_id", "course_dates.qualified_at",
          Arel.sql("COALESCE(event_participations.actual_days, events.training_days)"))
    end

    def qualifying_external_training_rows
      ExternalTraining
        .joins("INNER JOIN event_kind_qualification_kinds ekqk " \
          "ON ekqk.event_kind_id = external_trainings.event_kind_id")
        .where(ekqk: {category: "qualification", role: ROLE_KIND})
        .pluck(:person_id, "ekqk.qualification_kind_id", :finish_at, :training_days)
    end

    def event_kinds_by_qualification_kind
      @event_kinds_by_qualification_kind ||= mapped_event_kinds.index_by do |event_kind|
        kind_ids = event_kind.qualification_kinds("qualification", ROLE_KIND).pluck(:id)
        unless kind_ids.one?
          raise "Event kind #{event_kind.short_name} must qualify for exactly one " \
            "qualification kind, but qualifies for #{kind_ids.size}"
        end

        kind_ids.first
      end
    end

    def mapped_event_kinds
      EVENT_KIND_SHORT_NAMES.map do |short_name|
        kinds = Event::Kind.joins(:translations)
          .where(event_kind_translations: {short_name: short_name}).distinct.to_a
        raise "Expected one event kind #{short_name}, found #{kinds.size}" unless kinds.one?

        kinds.first
      end
    end
  end
end
