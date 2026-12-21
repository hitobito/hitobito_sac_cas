# frozen_string_literal: true

#  Copyright (c) 2026, Schweizer Alpen-Club. This file is part of
#  hitobito_sac_cas and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_sac_cas

# Approximation formulas by swisstopo, accurate to about one meter.
# See https://www.swisstopo.admin.ch/dam/de/sd-web/c46Fz-MHIc3u/refsys-DE.pdf
# Check at https://www.swisstopo.admin.ch/de/koordinaten-konvertieren-navref
class SwissCoordinates
  LV03_EAST_OFFSET = 2_000_000
  LV03_NORTH_OFFSET = 1_000_000
  BERN_EAST = 2_600_000
  BERN_NORTH = 1_200_000
  WGS84_PRECISION = 5

  attr_reader :lv95_east, :lv95_north

  def initialize(lv95_east, lv95_north)
    @lv95_east = lv95_east
    @lv95_north = lv95_north
  end

  def lv03
    [lv95_east - LV03_EAST_OFFSET, lv95_north - LV03_NORTH_OFFSET]
  end

  def wgs84
    [latitude, longitude].map { |degrees| degrees.round(WGS84_PRECISION) }
  end

  private

  def latitude
    east = east_from_bern
    north = north_from_bern
    to_degrees(16.9023892 +
      3.238272 * north -
      0.270978 * east**2 -
      0.002528 * north**2 -
      0.0447 * east**2 * north -
      0.0140 * north**3)
  end

  def longitude
    east = east_from_bern
    north = north_from_bern
    to_degrees(2.6779094 +
      4.728982 * east +
      0.791484 * east * north +
      0.1306 * east * north**2 -
      0.0436 * east**3)
  end

  def east_from_bern
    (lv95_east - BERN_EAST) / 1_000_000.0
  end

  def north_from_bern
    (lv95_north - BERN_NORTH) / 1_000_000.0
  end

  def to_degrees(ten_thousand_arcseconds)
    ten_thousand_arcseconds * 100 / 36
  end
end
