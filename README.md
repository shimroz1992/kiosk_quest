# Kiosk Quest 🍔⚡

A Rails 7 API-only service that accepts kiosk orders, calculates pricing with optional discount, and schedules prep time across two parallel kitchen stations.

---

## Requirements

- Ruby 3.0+
- Rails 7.1
- Bundler

---

## Setup

```bash
git clone <repo-url>
cd kiosk_quest
bundle install
```

No database required — this is a stateless API.

---

## How to run the service

```bash
bundle exec rails server
```

Server starts at `http://localhost:3000`

---

## How to run tests

```bash
bundle exec rspec
```

Run with detailed output:

```bash
bundle exec rspec --format documentation
```

Run a specific file:

```bash
bundle exec rspec spec/services/order_calculator_spec.rb
bundle exec rspec spec/requests/orders_spec.rb
```

---

## API Usage

### `POST /order`

**Request**

```bash
curl -X POST http://localhost:3000/order \
  -H "Content-Type: application/json" \
  -d '{
    "items": [
      {"item_id": 1, "qty": 2},
      {"item_id": 2, "qty": 1},
      {"item_id": 3, "qty": 1}
    ]
  }'
```

**Response `201 Created`**

```json
{
  "subtotal_cents": 2696,
  "discount_cents": 270,
  "total_cents": 2426,
  "estimated_prep_seconds": 180,
  "prep_schedule": [
    [1, 180],
    [2, 135]
  ]
}
```

---

## Validation errors `400 Bad Request`

| Scenario | Error message |
|---|---|
| `items` missing or empty | `items is required and must not be empty` |
| `qty` is 0, negative, or non-integer | `qty at position N must be a positive integer` |
| `item_id` not on the menu | `item_id X does not exist (position N)` |

---

## Menu

| item_id | name | price | prep time |
|---|---|---|---|
| 1 | Cheeseburger | $8.99 | 90s |
| 2 | Fries | $3.99 | 60s |
| 3 | Milkshake | $4.99 | 75s |
| 4 | Salad | $6.99 | 45s |
| 5 | Nuggets | $5.99 | 80s |

---

## Pricing rules

- `subtotal_cents = sum(price_cents × qty)`
- 10% discount applied when `subtotal_cents >= 2000` (rounded to nearest cent)
- `total_cents = subtotal_cents - discount_cents`

---

## Prep scheduling

The kitchen runs **2 parallel stations**. Each line item is assigned to the station with the lowest current load (greedy, in request order).

`estimated_prep_seconds = max(station_1_load, station_2_load)`

---

## Project structure

```
app/
  constants/menu.rb              # Hard-coded menu data
  controllers/
    application_controller.rb
    orders_controller.rb         # POST /order — delegates to service
  services/
    order_calculator.rb          # All business logic + validation
config/
  routes.rb
spec/
  requests/orders_spec.rb        # API integration tests
  services/order_calculator_spec.rb  # Unit tests
```