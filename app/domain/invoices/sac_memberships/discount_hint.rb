# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

module Invoices
  module SacMemberships
    class DiscountHint
      ANNOUNCEMENT_LEAD_TIME = 1.month

      Discount = Data.define(:date, :percent) do
        def waived? = percent >= 100

        def formatted_date = I18n.l(date, format: :day_month)
      end

      def initialize(config, date)
        @config = config
        @date = date
      end

      def to_s
        if current && upcoming
          change_text
        elsif current || upcoming
          single_text(current || upcoming)
        end
      end

      private

      attr_reader :config, :date

      def change_text
        translate(upcoming.waived? ? :change_to_waived : :change,
          date: upcoming.formatted_date, percent: current.percent, next_percent: upcoming.percent)
      end

      def single_text(discount)
        translate(single_key(discount), date: discount.formatted_date, percent: discount.percent)
      end

      def single_key(discount)
        if discount.waived?
          :waived
        elsif discount == discounts.last
          :last_discount
        else
          :discount
        end
      end

      def current = discounts.reverse.find { |discount| discount.date <= date }

      def upcoming
        discounts.find do |discount|
          discount.date > date && discount.date - ANNOUNCEMENT_LEAD_TIME <= date
        end
      end

      def discounts
        @discounts ||= build_discounts.select { |d| d.percent.positive? }.sort_by(&:date)
      end

      def build_discounts
        return [] unless config

        (1..3).filter_map do |index|
          day_month = config.public_send(:"discount_date_#{index}")
          next if day_month.blank?

          day, month = day_month.split(".").map(&:to_i)
          Discount.new(Date.new(date.year, month, day),
            config.public_send(:"discount_percent_#{index}").to_i)
        end
      end

      def translate(key, **) = I18n.t(key, scope: "invoices.sac_memberships.discount_hint", **)
    end
  end
end
