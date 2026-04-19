# frozen_string_literal: true

require "rails_helper"

RSpec.describe OrderCalculator do
  def item(item_id, qty)
    { item_id: item_id, qty: qty }
  end

  describe "validation" do
    context "when items is nil" do
      it "raises ValidationError" do
        expect { described_class.call(nil) }
          .to raise_error(OrderCalculator::ValidationError, /required/)
      end
    end

    context "when items is an empty array" do
      it "raises ValidationError" do
        expect { described_class.call([]) }
          .to raise_error(OrderCalculator::ValidationError, /required/)
      end
    end

    context "when qty is zero" do
      it "raises ValidationError" do
        expect { described_class.call([item(1, 0)]) }
          .to raise_error(OrderCalculator::ValidationError, /positive integer/)
      end
    end

    context "when qty is negative" do
      it "raises ValidationError" do
        expect { described_class.call([item(1, -2)]) }
          .to raise_error(OrderCalculator::ValidationError, /positive integer/)
      end
    end

    context "when qty is a string" do
      it "raises ValidationError" do
        expect { described_class.call([{ item_id: 1, qty: "abc" }]) }
          .to raise_error(OrderCalculator::ValidationError, /positive integer/)
      end
    end

    context "when item_id does not exist in the menu" do
      it "raises ValidationError mentioning the unknown id" do
        expect { described_class.call([{ item_id: 99, qty: 1 }]) }
          .to raise_error(OrderCalculator::ValidationError, /99/)
      end
    end

    context "when item_id is nil" do
      it "raises ValidationError" do
        expect { described_class.call([{ item_id: nil, qty: 1 }]) }
          .to raise_error(OrderCalculator::ValidationError, /positive integer/)
      end
    end

    context "when the second item is invalid" do
      it "raises ValidationError mentioning the position" do
        expect { described_class.call([item(1, 2), item(1, -1)]) }
          .to raise_error(OrderCalculator::ValidationError, /position 2/)
      end
    end
  end

  describe "subtotal calculation" do
    it "computes subtotal as sum of price_cents × qty" do
      # Cheeseburger(899)×2 + Fries(399)×1 = 2197
      result = described_class.call([item(1, 2), item(2, 1)])
      expect(result[:subtotal_cents]).to eq(2_197)
    end

    it "handles a single item" do
      result = described_class.call([item(3, 1)]) # Milkshake 499
      expect(result[:subtotal_cents]).to eq(499)
    end
  end

  describe "discount logic" do
    context "when subtotal is below 2000 cents" do
      it "applies no discount" do
        result = described_class.call([item(2, 1)]) # Fries 399
        expect(result[:discount_cents]).to eq(0)
        expect(result[:total_cents]).to eq(399)
      end
    end

    context "when subtotal is above 2000 cents" do
      it "applies 10% discount rounded to nearest cent" do
        # Cheeseburger(899)×2 + Fries(399)×1 = 2197
        # discount = round(2197 × 0.10) = 220
        result = described_class.call([item(1, 2), item(2, 1)])
        expect(result[:discount_cents]).to eq(220)
        expect(result[:total_cents]).to eq(1_977)
      end
    end

    context "when subtotal uses all 5 items" do
      it "computes discount correctly" do
        # 899+399+499+699+599 = 3095, discount = round(3095 × 0.10) = 310
        result = described_class.call((1..5).map { |id| item(id, 1) })
        expect(result[:discount_cents]).to eq(310)
        expect(result[:total_cents]).to eq(2_785)
      end
    end
  end

  describe "prep-time scheduling" do
    context "with the assessment example: item 1×2, item 2×1, item 3×1" do
      subject(:result) do
        described_class.call([item(1, 2), item(2, 1), item(3, 1)])
      end

      it "returns estimated_prep_seconds of 180" do
        # S1: 90×2=180, S2: 60+75=135 → max=180
        expect(result[:estimated_prep_seconds]).to eq(180)
      end

      it "returns prep_schedule as [[1, 180], [2, 135]]" do
        expect(result[:prep_schedule]).to eq([[1, 180], [2, 135]])
      end

      it "lists the higher-load station first" do
        first, second = result[:prep_schedule]
        expect(first[1]).to be >= second[1]
      end
    end

    context "when both stations end with equal load" do
      it "returns two entries in the schedule" do
        result = described_class.call([item(2, 1), item(2, 1)])
        expect(result[:prep_schedule].length).to eq(2)
        expect(result[:estimated_prep_seconds]).to eq(60)
      end
    end

    context "with a single item" do
      it "assigns to station 1 and station 2 stays at 0" do
        result = described_class.call([item(1, 1)]) # 90s
        expect(result[:prep_schedule].first).to eq([1, 90])
        expect(result[:estimated_prep_seconds]).to eq(90)
      end
    end

    it "respects request order when assigning to stations" do
      # Nuggets(80)×3=240 → S1, Salad(45)×1=45 → S2
      result = described_class.call([item(5, 3), item(4, 1)])
      expect(result[:estimated_prep_seconds]).to eq(240)
    end
  end

  describe "prep_schedule ordering" do
    it "is always sorted descending by total_seconds" do
      result = described_class.call([item(1, 2), item(2, 1), item(3, 1)])
      loads = result[:prep_schedule].map(&:last)
      expect(loads).to eq(loads.sort.reverse)
    end
  end
end