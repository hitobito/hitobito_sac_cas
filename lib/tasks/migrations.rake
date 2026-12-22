# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

namespace :migrations do
  namespace :round_external_training_days do
    desc "Round ExternalTraining#training_days to half or full days and recalculate " \
      "affected qualifications"
    task migrate: :environment do
      Migrations::RoundExternalTrainingDays.new.migrate
    end

    desc "Export the Mitgliedernummer of people affected by round_external_training_days:migrate"
    task list_affected_people: :environment do
      puts Migrations::RoundExternalTrainingDays.new.list_affected_people
    end

    desc "Export all currently active qualifications"
    task list_active_qualifications: :environment do
      puts Migrations::RoundExternalTrainingDays.new.list_active_qualifications
    end
  end

  namespace :attach_external_trainings_to_qualifications do
    desc "Attach external trainings to time-limited qualifications without qualifying course " \
      "and recalculate them. Set DRY_RUN=true to roll back and only export the changes"
    task migrate: :environment do
      dry_run = ActiveModel::Type::Boolean.new.cast(ENV.fetch("DRY_RUN", false))
      puts Migrations::AttachExternalTrainingsToQualifications.new(dry_run:).migrate
    end

    desc "Export time-limited qualifications of unmapped kinds without qualifying course"
    task list_unmapped_qualifications: :environment do
      puts Migrations::AttachExternalTrainingsToQualifications.new.list_unmapped_qualifications
    end

    desc "Export qualifications whose qualifying course has too few training days"
    task list_short_course_qualifications: :environment do
      puts Migrations::AttachExternalTrainingsToQualifications.new.list_short_course_qualifications
    end
  end
end
