# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

module SacCas
  module PaperTrail
    module VersionChangesetPresenter
      private

      def enum_translation(attr, value)
        if item_class == ::HutOpening && ::HutOpening::MONTHS.include?(attr.to_s)
          ::HutOpening.send(:"#{attr}_labels")[value.to_s.to_sym]
        else
          super
        end
      end
    end
  end
end
