require "test_helper"

class CalculationsControllerTest < ActionDispatch::IntegrationTest
  test "root page renders shortened social metadata" do
    get root_path

    assert_response :success
    assert_select "title", "US Inflation Calculator With CPI Data | Fiat Watch"
    assert_select "meta[property=?][content=?]", "og:title", "US Inflation Calculator With CPI Data | Fiat Watch"
    assert_select "link[rel=?][href=?]", "canonical", "http://www.example.com/"
    assert_select "meta[property=?][content=?]", "og:url", "http://www.example.com/"
    assert_select "meta[property=?][content=?]", "og:image", "http://www.example.com/opengraph-card.png"
    assert_select "meta[name=?][content=?]", "twitter:image", "http://www.example.com/opengraph-card.png"
    assert_select "meta[name=?][content=?]", "theme-color", "#FFD03A"
    assert_select "header p", "Financial tools for understanding prices, value, and purchasing power."
    assert_select "h1", /US inflation calculator\s+\$X in year A equals \$Y in year B\./
    assert_select ".dollar-grid[aria-hidden=?]", "true", count: 1
    assert_select "#calculator-panel" do
      assert_select "turbo-frame#result"
      assert_select "turbo-frame#result[autoscroll]", count: 0
      assert_select "form[data-turbo-frame=?]", "result"
      assert_select "label[for=?]", "amount", text: "Amount"
      assert_select "label[for=?]", "from_year", text: "From year"
      assert_select "label[for=?]", "to_year", text: "To year"
      assert_select "a", text: "Do another calculation", count: 0
    end
    assert_select "[aria-label=?]", "Calculator features", count: 0
    [
      salary_inflation_calculator_path,
      rent_inflation_calculator_path,
      grocery_inflation_calculator_path,
      gas_inflation_calculator_path,
      car_price_inflation_calculator_path,
      college_tuition_inflation_calculator_path,
      minimum_wage_inflation_calculator_path
    ].each do |path|
      assert_select "a[href=?]", path
    end
    AveragePriceProducts.all.each do |product|
      assert_select "a[href=?]", cost_item_path(product.slug), text: "Historical #{product.price_name} prices"
    end
  end

  test "successful calculation renders analytics event data without sponsor slot" do
    get calculation_path, params: { amount: "100", from_year: "2000", to_year: CpiCalculator.latest_year }

    assert_response :success
    assert_select "meta[property=?][content=?]", "og:title", "CPI Inflation Calculator: 2000 to #{CpiCalculator.latest_year} | Fiat Watch"
    assert_select "meta[property=?][content*=?]", "og:description", "same purchasing power"
    assert_select "[data-analytics-event-name-value=?]", "calculation_completed"
    assert_select "[data-analytics-params-value*=?]", '"amount":100.0'
    assert_select "[data-analytics-params-value*=?]", '"from_year":2000'
    assert_select "[data-analytics-params-value*=?]", '"to_year":' + CpiCalculator.latest_year.to_s
    assert_select "#calculator-panel > turbo-frame#result" do
      assert_select "[role=?]", "status" do
        assert_select "p", text: "Calculated result", count: 0
        assert_select "p", text: /is like spending/, count: 0
        assert_select "p", text: /\Ain #{CpiCalculator.latest_year}\.\z/, count: 0
        assert_select ".calculation-result-value.w-full.bg-primary" do
          assert_select "span", text: "Then · 2000"
          assert_select "span", text: "$100.00"
          assert_select "span", text: "Now · #{CpiCalculator.latest_year}"
          assert_select "strong.font-black", text: CpiCalculator.convert(amount: 100, from_year: 2000, to_year: CpiCalculator.latest_year).converted_formatted, count: 1
          assert_select "[aria-hidden=?]", "true", text: "→"
        end
        assert_select "figure[data-controller=?]", "price-chart", count: 1 do |charts|
          chart = charts.first
          years = JSON.parse(chart["data-price-chart-years-value"])
          prices = JSON.parse(chart["data-price-chart-prices-value"])

          assert_equal 2000, years.first
          assert_equal CpiCalculator.latest_year, years.last
          assert_in_delta 100, prices.first
          assert_in_delta CpiCalculator.convert(amount: 100, from_year: 2000, to_year: CpiCalculator.latest_year).converted, prices.last
          assert_select "figcaption", text: /Prices rose/
          assert_select "canvas[data-price-chart-target=?][role=?]", "canvas", "img", count: 1
        end
      end
      assert_select "form[data-turbo-frame=?]", "result", count: 0
      assert_select "a[href=?][data-turbo-frame=?][data-turbo-action=?]", root_path, "result", "advance", text: "Do another calculation", count: 1
    end
    assert_select "turbo-frame#result[autoscroll]", count: 0
    assert_select "aside[aria-label=?]", "Advertising", count: 0
  end

  test "invalid calculation does not render success analytics or sponsor slot" do
    get calculation_path, params: { amount: "-1", from_year: "2000", to_year: CpiCalculator.latest_year }

    assert_response :success
    assert_select "[role=?]", "alert"
    assert_select "[data-analytics-event-name-value=?]", "calculation_completed", count: 0
    assert_select "#calculator-panel > turbo-frame#result" do
      assert_select "form[data-turbo-frame=?]", "result", count: 1
      assert_select "a", text: "Do another calculation", count: 0
    end
    assert_select "aside[aria-label=?]", "Advertising", count: 0
  end
end
