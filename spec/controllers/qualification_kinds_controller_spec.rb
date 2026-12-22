# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

require "spec_helper"

describe QualificationKindsController do
  before { sign_in(people(:admin)) }

  it "PATCH update sets manually_assignable" do
    kind = qualification_kinds(:ski_leader)

    patch :update, params: {id: kind.id, qualification_kind: {manually_assignable: true}}

    expect(kind.reload).to be_manually_assignable
  end
end
