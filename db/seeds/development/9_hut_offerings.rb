# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas.

hut_offerings = {
  ["gastronomy", "Gastronomie"] => {
    "drinks" => "Getränke",
    "half_board" => "Halbpension",
    "vegetarian_menus" => "Vegetarische Menus"
  },
  ["infrastructure", "Infrastruktur"] => {
    "guest_shower" => "Gästedusche",
    "cable_car" => "Transportseilbahn",
    "gender_separated_toilets" => "Geschlechtergetrennte Toiletten"
  },
  ["payment_methods", "Bezahlungsmöglichkeiten"] => {
    "credit_card" => "Kreditkarte",
    "postcard" => "Postcard",
    "twint" => "Twint"
  },
  ["nearby_offerings", "Angebot in naher Umgebung"] => {
    "climbing_garden" => "Klettergarten",
    "lake" => "See",
    "guided_tours" => "Geführte Touren ab Hütte"
  },
  ["suitable_for", "Hütte geeignet für"] => {
    "families_with_children" => "Familien mit Kindern",
    "guests_with_dogs" => "Gäste mit Hund",
    "groups_camps_courses" => "Gruppen/Lager/Kurse",
    "schools" => "Schulen"
  }
}

unless HutOffering.with_deleted.exists?
  I18n.with_locale(:de) do
    hut_offerings.each.with_index(1) do |((main_key, main_label), children), main_order|
      main = HutOffering.create!(key: main_key, label: main_label, order: main_order)
      children.each.with_index(1) do |(key, label), order|
        HutOffering.create!(parent: main, key: key, label: label, order: order)
      end
    end
  end
end
