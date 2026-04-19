# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /order", type: :request do
  let(:headers) { { "CONTENT_TYPE" => "application/json" } }

  def post_order(body)
    post "/order", params: body.to_json, headers: headers
  end

  def json_body
    JSON.parse(response.body, symbolize_names: true)
  end

  describe "successful order creation" do
    context "with the assessment example: Cheeseburger×2, Fries×1, Milkshake×1" do
      before do
        post_order(items: [
          { item_id: 1, qty: 2 },
          { item_id: 2, qty: 1 },
          { item_id: 3, qty: 1 }
        ])
      end

      it "returns HTTP 201 Created" do
        expect(response).to have_http_status(:created)
      end

      it "returns correct subtotal_cents (2696)" do
        # 899×2 + 399 + 499 = 2696
        expect(json_body[:subtotal_cents]).to eq(2_696)
      end

      it "applies 10% discount (270)" do
        expect(json_body[:discount_cents]).to eq(270)
      end

      it "returns correct total_cents (2426)" do
        expect(json_body[:total_cents]).to eq(2_426)
      end

      it "returns estimated_prep_seconds of 180" do
        expect(json_body[:estimated_prep_seconds]).to eq(180)
      end

      it "returns prep_schedule sorted descending" do
        expect(json_body[:prep_schedule]).to eq([[1, 180], [2, 135]])
      end
    end

    context "when subtotal is below 2000 (no discount)" do
      before { post_order(items: [{ item_id: 2, qty: 1 }]) }

      it "returns HTTP 201" do
        expect(response).to have_http_status(:created)
      end

      it "applies zero discount" do
        expect(json_body[:discount_cents]).to eq(0)
        expect(json_body[:total_cents]).to eq(399)
      end
    end

    context "with all 5 menu items" do
      before { post_order(items: (1..5).map { |id| { item_id: id, qty: 1 } }) }

      it "returns HTTP 201" do
        expect(response).to have_http_status(:created)
      end

      it "returns a prep_schedule with exactly 2 entries" do
        expect(json_body[:prep_schedule].length).to eq(2)
      end

      it "keeps prep_schedule sorted descending" do
        loads = json_body[:prep_schedule].map(&:last)
        expect(loads).to eq(loads.sort.reverse)
      end
    end
  end

  describe "validation errors" do
    shared_examples "a 400 response" do
      it "returns HTTP 400" do
        expect(response).to have_http_status(:bad_request)
      end

      it "returns an error key in the body" do
        expect(json_body).to have_key(:error)
      end

      it "returns a non-empty error message" do
        expect(json_body[:error]).to be_a(String).and(be_present)
      end
    end

    context "when items is missing" do
      before { post_order({}) }
      include_examples "a 400 response"
    end

    context "when items is an empty array" do
      before { post_order(items: []) }
      include_examples "a 400 response"
    end

    context "when qty is zero" do
      before { post_order(items: [{ item_id: 1, qty: 0 }]) }
      include_examples "a 400 response"
    end

    context "when qty is negative" do
      before { post_order(items: [{ item_id: 1, qty: -3 }]) }
      include_examples "a 400 response"
    end

    context "when qty is a string" do
      before { post_order(items: [{ item_id: 1, qty: "abc" }]) }
      include_examples "a 400 response"
    end

    context "when item_id does not exist in the menu" do
      before { post_order(items: [{ item_id: 99, qty: 1 }]) }
      include_examples "a 400 response"

      it "mentions the unknown item_id in the error message" do
        expect(json_body[:error]).to include("99")
      end
    end

    context "when item_id is missing" do
      before { post_order(items: [{ qty: 2 }]) }
      include_examples "a 400 response"
    end

    context "when the second item has an invalid qty" do
      before do
        post_order(items: [
          { item_id: 1, qty: 2 },
          { item_id: 2, qty: -1 }
        ])
      end
      include_examples "a 400 response"

      it "mentions position 2 in the error message" do
        expect(json_body[:error]).to include("2")
      end
    end
  end
end