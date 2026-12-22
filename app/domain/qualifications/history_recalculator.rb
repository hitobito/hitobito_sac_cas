# frozen_string_literal: true

#  Copyright (c) 2012-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

module Qualifications
  class HistoryRecalculator
    ROLE_KIND = "participant"

    def initialize(person, event)
      @person = person
      @event = event
    end

    def issue
      Qualification.transaction do
        with_adjusted_qualifications do
          issue_action(@event)
        end
      end
    end

    def revoke
      Qualification.transaction do
        with_adjusted_qualifications do
          Event::Qualifier::RevokeAction.new(@person, @event, ROLE_KIND).run
        end
      end
    end

    private

    def with_adjusted_qualifications
      destroy_later_qualifications
      yield
      create_later_qualifications
    end

    def create_later_qualifications
      sorted_later_events.each do |event|
        issue_action(event)
      end
    end

    def issue_action(event)
      Event::Qualifier::QualifyAction.new(@person, event, ROLE_KIND).run
      Event::Qualifier::ProlongAction.new(@person, event, ROLE_KIND).run
    end

    def destroy_later_qualifications
      @person.qualifications
        .where(qualification_kind: qualifying_and_prolonging_kinds)
        .where("qualified_at > ?", @event.qualification_date)
        .destroy_all
    end

    def sorted_later_events
      courses_loader
        .load
        .reject { |c| current_event?(c) }
        .sort_by(&:qualification_date)
    end

    def current_event?(course_record)
      course_record.record_type == @event.class.base_class &&
        course_record.id == @event.id &&
        course_record.qualification_date == @event.qualification_date
    end

    def courses_loader
      @courses_loader ||= Event::TrainingDays::CoursesLoader.new(
        @person.id,
        ROLE_KIND,
        qualifying_and_prolonging_kinds,
        @event.qualification_date,
        Time.zone.today
      )
    end

    def qualifying_and_prolonging_kinds
      @event.kind.qualification_kinds(%w[qualification prolongation], ROLE_KIND)
    end
  end
end
