# frozen_string_literal: true

class OrderCalculator
  DISCOUNT_THRESHOLD_CENTS = 2_000
  DISCOUNT_RATE             = 0.10
  NUM_STATIONS              = 2

  class ValidationError < StandardError; end

  def self.call(items)
    new(items).calculate
  end

  def initialize(items)
    @items = items
  end

  def calculate
    validate!
    subtotal = compute_subtotal
    discount = compute_discount(subtotal)
    {
      subtotal_cents:         subtotal,
      discount_cents:         discount,
      total_cents:            subtotal - discount,
      estimated_prep_seconds: estimated_prep,
      prep_schedule:          prep_schedule
    }
  end

  private

  def validate!
    raise ValidationError, "items is required and must not be empty" if @items.blank?
    raise ValidationError, "items must be an array"                  unless @items.is_a?(Array)

    @items = @items.map.with_index(1) do |entry, position|
      item_id = cast_positive_integer(entry[:item_id], "item_id", position)
      qty     = cast_positive_integer(entry[:qty],     "qty",     position)

      raise ValidationError, "item_id #{item_id} does not exist (position #{position})" \
        unless MENU.key?(item_id)

      { item_id: item_id, qty: qty }
    end
  end

  def cast_positive_integer(value, field, position)
    int = Integer(value)
    raise ArgumentError unless int.positive?
    int
  rescue ArgumentError, TypeError
    raise ValidationError,
          "#{field} at position #{position} must be a positive integer (got: #{value.inspect})"
  end

  def compute_subtotal
    @items.sum { |item| MENU[item[:item_id]][:price_cents] * item[:qty] }
  end

  def compute_discount(subtotal)
    return 0 unless subtotal >= DISCOUNT_THRESHOLD_CENTS
    (subtotal * DISCOUNT_RATE).round
  end

  def station_loads
    @station_loads ||= begin
      stations = (1..NUM_STATIONS).each_with_object({}) { |id, h| h[id] = 0 }
      @items.each do |item|
        line_prep = MENU[item[:item_id]][:prep_seconds] * item[:qty]
        lightest  = stations.min_by { |_id, load| load }.first
        stations[lightest] += line_prep
      end
      stations
    end
  end

  def estimated_prep = station_loads.values.max
  def prep_schedule  = station_loads.map { |id, s| [id, s] }.sort_by { |_id, s| -s }
end