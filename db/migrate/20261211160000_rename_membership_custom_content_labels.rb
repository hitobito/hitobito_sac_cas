# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class RenameMembershipCustomContentLabels < ActiveRecord::Migration[8.0]
  LABELS = {
    "memberships_terminate_abo_magazin_abonnent" => "Abo Magazin: Kündigungsbestätigung",
    "memberships_terminate_sac_membership_confirmation" => "Mitgliedschaften: Bestätigung Austritt",
    "people_registration_rejected" => "Mitgliedschaften: Antragsablehnung",
    "people_registration_approved" => "Mitgliedschaften: Antragsbestätigung",
    "join_zusatzsektion_confirmation" =>
      "Mitgliedschaften: Bestellbestätigung Zusatzsektion ohne Freigabe",
    "join_zusatzsektion_approval_pending_confirmation" =>
      "Mitgliedschaften: Bestellbestätigung Zusatzsektion mit Freigabe",
    "sektion_signup_confirmation" => "Mitgliedschaften: Bestellbestätigung ohne Freigabe",
    "sektion_signup_approval_pending_confirmation" =>
      "Mitgliedschaften: Bestellbestätigung mit Freigabe",
    "invoices_sac_membership_activated" => "Mitgliedschaften: Mitgliedschaftsaktivierung"
  }.freeze

  def up
    LABELS.each do |key, label|
      execute(<<~SQL.squish)
        UPDATE custom_content_translations
        SET label = #{connection.quote(label)}
        FROM custom_contents
        WHERE custom_contents.id = custom_content_translations.custom_content_id
          AND custom_contents.key = #{connection.quote(key)}
          AND custom_content_translations.locale = 'de'
      SQL
    end
  end

  def down
  end
end
