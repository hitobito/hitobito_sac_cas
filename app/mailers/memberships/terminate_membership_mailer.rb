# frozen_string_literal: true

#  Copyright (c) 2024-2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

class Memberships::TerminateMembershipMailer < ApplicationMailer
  include CommonMailerPlaceholders

  TERMINATE_MEMBERSHIP = "memberships_terminate_sac_membership_confirmation"
  LEAVE_ZUSATZSEKTION = "memberships_leave_zusatzsektion_confirmation"

  def terminate_membership(person, sektion, terminate_on, mail_mitglied)
    zusatzsektion_emails = person.sac_membership.zusatzsektionen.map(&:email)
    send_confirmation(TERMINATE_MEMBERSHIP, person, sektion, terminate_on, mail_mitglied,
      bcc: zusatzsektion_emails)
  end

  def leave_zusatzsektion(person, sektion, terminate_on, mail_mitglied)
    send_confirmation(LEAVE_ZUSATZSEKTION, person, sektion, terminate_on, mail_mitglied)
  end

  private

  def send_confirmation(key, person, sektion, terminate_on, mail_mitglied, bcc: [])
    @person = person
    @sektion = sektion
    headers[:cc] = Group::Geschaeftsstelle.first.email
    headers[:bcc] = [mail_mitglied ? sektion.email : nil, SacCas::MV_EMAIL, *bcc].compact_blank

    I18n.with_locale(person.language) do
      @terminate_on = I18n.l(terminate_on)
      compose(mail_mitglied ? person : sektion.email, key)
    end
  end

  def placeholder_person_name
    @person.to_s
  end

  def placeholder_section_name
    @sektion.name
  end

  def placeholder_terminate_on
    @terminate_on
  end
end
