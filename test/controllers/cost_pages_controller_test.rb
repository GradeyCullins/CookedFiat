require "test_helper"

class CostPagesControllerTest < ActionDispatch::IntegrationTest
  test "gas cost page renders historical price and adjusted value" do
    get cost_page_path("gas", 1980)

    assert_response :success
    assert_select "title", "How Much Did Gas Cost in 1980? | Fiat Watch"
    description = "Gas cost $1.25 per gallon in 1980, based on BLS average price data. See the inflation-adjusted value in #{CpiCalculator.latest_year} dollars."
    assert_select "meta[name=?][content=?]", "description", description
    assert_select "meta[property=?][content=?]", "og:description", description
    assert_select "meta[name=?][content=?]", "twitter:description", description
    assert_select "head script[type=?]", "application/ld+json", count: 1 do |scripts|
      faq = JSON.parse(scripts.first.text)

      assert_equal "https://schema.org", faq.fetch("@context")
      assert_equal "FAQPage", faq.fetch("@type")
      assert_equal "How much did gas cost in 1980?", faq.dig("mainEntity", 0, "name")
      assert_equal "Gas cost $1.25 per gallon in 1980, based on Gasoline, unleaded regular, per gallon/3.785 liters from U.S. Bureau of Labor Statistics Average Price Data.", faq.dig("mainEntity", 0, "acceptedAnswer", "text")
      assert_equal "What is $1.25 in 1980 worth in #{CpiCalculator.latest_year}?", faq.dig("mainEntity", 1, "name")
    end
    assert_select "link[rel=?][href$=?]", "canonical", cost_page_path("gas", 1980)
    assert_select "h1", "How much did gas cost in 1980?"
    assert_select "p", /Gas averaged \$1\.25 per gallon in 1980/
    assert_select "[data-nosnippet]", count: 0
    assert_select "a[href*=?]", calculation_path
    assert_select "a[href=?]", cost_item_path("gas"), text: "Historical gas prices"
    assert_select "a[href=?]", cost_page_path("gas", 1981), text: "Gas prices in 1981"
    assert_select "a[href=?]", cost_page_path("eggs", 1980), count: 0
    assert_select "a[href=?]", cost_page_path("bread", 1980), count: 0
    assert_select "a[href=?]", gas_inflation_calculator_path, text: "Gas inflation calculator"
    assert_select "p", /APU000074714/
    assert_select "#cost-page-hero > figure[data-controller=?][data-price-chart-highlight-year-value=?]", "price-chart", "1980", count: 1 do |charts|
      chart = charts.first
      years = JSON.parse(chart["data-price-chart-years-value"])
      prices = JSON.parse(chart["data-price-chart-prices-value"])

      assert_equal AveragePriceCatalog.find("gas").entries.map(&:first), years
      assert_equal AveragePriceCatalog.find("gas").entries.map(&:second), prices
      assert_equal "Gas average price", chart["data-price-chart-label-value"]
      assert_equal "per gallon", chart["data-price-chart-unit-value"]
      assert_select "canvas[data-price-chart-target=?][role=?]", "canvas", "img", count: 1
    end
  end

  test "ground beef page uses configured slug and source data" do
    get cost_page_path("ground-beef", 2020)

    assert_response :success
    assert_select "title", "How Much Did Ground Beef Cost in 2020? | Fiat Watch"
    assert_select "h1", "How much did ground beef cost in 2020?"
    assert_select "p", /Ground beef averaged \$4\.12 per pound in 2020/
    assert_select "p", /APU0000703112/
  end

  test "cost item hub links to all available year pages" do
    get cost_item_path("gas")

    assert_response :success
    assert_select "title", "Historical Gas Prices by Year | Fiat Watch"
    assert_select "link[rel=?][href$=?]", "canonical", cost_item_path("gas")
    assert_select "h1", "Historical gas prices by year"
    assert_select "table[aria-label=?]", "Gas prices by year" do
      assert_select "tbody tr", count: AveragePriceCatalog.find("gas").entries.length
      assert_select "a[href=?]", cost_page_path("gas", 1980), text: "View"
      assert_select "a[href=?]", cost_page_path("gas", 2025), text: "View"
      assert_select "[aria-hidden=?]", "true", text: "→", count: 0
    end
    assert_select "a[href=?]", cost_item_path("eggs"), count: 0
    assert_select "a[href=?]", gas_inflation_calculator_path, text: "Gas inflation calculator"
    assert_select "[data-nosnippet]", count: 0
  end

  test "unknown cost item hub returns not found" do
    get cost_item_path("not-a-product")

    assert_response :not_found
  end

  test "unknown cost page returns not found" do
    get cost_page_path("milk", 1980)

    assert_response :not_found
  end

  test "gas month page renders historical price and adjusted value" do
    get cost_month_page_path("gas", 2015, "03")

    assert_response :success
    assert_select "title", "How Much Did Gas Cost in March 2015? | Fiat Watch"
    description = "Gas cost $2.48 per gallon in March 2015, based on BLS average price data. See the inflation-adjusted value in #{CpiCalculator.latest_year} dollars."
    assert_select "meta[name=?][content=?]", "description", description
    assert_select "meta[property=?][content=?]", "og:description", description
    assert_select "meta[name=?][content=?]", "twitter:description", description
    assert_select "head script[type=?]", "application/ld+json", count: 1 do |scripts|
      faq = JSON.parse(scripts.first.text)

      assert_equal "https://schema.org", faq.fetch("@context")
      assert_equal "FAQPage", faq.fetch("@type")
      assert_equal "How much did gas cost in March 2015?", faq.dig("mainEntity", 0, "name")
      assert_equal "Gas cost $2.48 per gallon in March 2015, based on Gasoline, unleaded regular, per gallon/3.785 liters from U.S. Bureau of Labor Statistics Average Price Data.", faq.dig("mainEntity", 0, "acceptedAnswer", "text")
      assert_equal "What is $2.48 in March 2015 worth in #{CpiCalculator.latest_year}?", faq.dig("mainEntity", 1, "name")
    end
    assert_select "link[rel=?][href$=?]", "canonical", cost_month_page_path("gas", 2015, "03")
    assert_select "h1", "How much did gas cost in March 2015?"
    assert_select "p", /Gas averaged \$2\.48 per gallon in March 2015/
    assert_select "[data-nosnippet]", count: 0
    assert_select "a[href=?]", cost_page_path("gas", 2015), text: "Gas prices in 2015"
    assert_select "a[href=?]", cost_item_path("gas"), text: "Historical gas prices"
    assert_select "a[href=?]", cost_month_page_path("gas", 2015, "02"), text: "Gas prices in February 2015"
    assert_select "a[href=?]", cost_month_page_path("gas", 2015, "04"), text: "Gas prices in April 2015"
    assert_select "a[href=?]", cost_month_page_path("eggs", 2015, "03"), count: 0
    assert_select "a[href=?]", gas_inflation_calculator_path, text: "Gas inflation calculator"
  end

  test "gas year page links to its monthly price pages" do
    get cost_page_path("gas", 2015)

    assert_response :success
    assert_select "a[href=?]", cost_month_page_path("gas", 2015, "01"), text: /January 2015/
    assert_select "a[href=?]", cost_month_page_path("gas", 2015, "12"), text: /December 2015/
  end

  test "unknown cost month page returns not found" do
    get cost_month_page_path("gas", 2015, "13")

    assert_response :not_found
  end

  test "cost month page for a year outside item coverage returns not found" do
    get cost_month_page_path("milk", 1980, "01")

    assert_response :not_found
  end

  test "new food product renders annual and monthly history" do
    get cost_page_path("coffee", 2020)

    assert_response :success
    assert_select "h1", "How much did ground coffee cost in 2020?"
    assert_select "p", /Ground coffee averaged \$4\.43 per pound in 2020/
    assert_select "a[href=?]", grocery_inflation_calculator_path, text: "Grocery inflation calculator"

    get cost_month_page_path("coffee", 2020, "01")

    assert_response :success
    assert_select "h1", "How much did ground coffee cost in January 2020?"
    assert_select "p", /Ground coffee averaged \$4\.17 per pound in January 2020/
  end

  test "household energy product links to the general calculator" do
    get cost_page_path("electricity", 2020)

    assert_response :success
    assert_select "h1", "How much did electricity cost in 2020?"
    assert_select "a[href=?]", root_path, text: "US inflation calculator"
  end
end
