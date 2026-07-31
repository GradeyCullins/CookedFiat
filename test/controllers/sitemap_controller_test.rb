require "test_helper"

class SitemapControllerTest < ActionDispatch::IntegrationTest
  test "sitemap includes monetization seo pages" do
    https!
    host! "fiat.watch"
    get sitemap_path

    assert_response :success
    assert_not_includes response.body, "www.fiat.watch"
    assert_not_includes response.body, "http://fiat.watch"
    assert_includes response.body, salary_inflation_calculator_url
    assert_includes response.body, rent_inflation_calculator_url
    assert_includes response.body, grocery_inflation_calculator_url
    assert_includes response.body, gas_inflation_calculator_url
    assert_includes response.body, car_price_inflation_calculator_url
    assert_includes response.body, college_tuition_inflation_calculator_url
    assert_includes response.body, minimum_wage_inflation_calculator_url
    assert_includes response.body, cost_item_url("gas")
    assert_includes response.body, cost_item_url("ground-beef")
    assert_includes response.body, cost_item_url("coffee")
    assert_includes response.body, cost_page_url("gas", 1980)
    assert_includes response.body, cost_page_url("ground-beef", 2020)
    assert_includes response.body, cost_month_page_url("coffee", 2020, "01")
    expected_url_count =
      8 +
      AveragePriceCatalog.all.size +
      AveragePriceCatalog.entries.size +
      AveragePriceMonthlyCatalog.all.sum { |item| item.entries.size } +
      (SitemapController::HIGHLIGHT_AMOUNTS.size * SitemapController::HIGHLIGHT_FROM_YEARS.size)
    actual_url_count = response.body.scan("<url>").size
    assert_equal expected_url_count, actual_url_count
    assert_operator actual_url_count, :<, 50_000
  end

  test "html sitemap lists calculator and cost pages" do
    get html_sitemap_path

    assert_response :success
    assert_select "title", "Sitemap | Fiat Watch"
    assert_select "h1", "Fiat Watch sitemap"
    assert_select "a[href=?]", root_path, text: "US inflation calculator"
    assert_select "a[href=?]", gas_inflation_calculator_path, text: "Gas inflation calculator"
    AveragePriceCatalog.all.each do |item|
      assert_select "a[href=?]", cost_item_path(item.slug), text: item.historical_label
    end
    assert_select "a[href=?]", cost_page_path("gas", 1980), count: 0
    assert_select "a[href=?]", cost_page_path("ground-beef", 2020), count: 0
    assert_select "a[href=?]", sitemap_path, text: "sitemap.xml"
  end
end
