require "test_helper"

class AveragePriceProductsTest < ActiveSupport::TestCase
  test "manifest contains the approved unique product set" do
    products = AveragePriceProducts.all

    assert_equal 79, products.size
    assert_equal products.size, products.map(&:slug).uniq.size
    assert_equal products.size, products.map(&:series_id).uniq.size
    assert_equal "APU000074714", AveragePriceProducts.find("gas").series_id
    assert_equal "APU0000708111", AveragePriceProducts.find("eggs").series_id
    assert_equal "APU0000702111", AveragePriceProducts.find("bread").series_id
    assert_equal "APU0000709112", AveragePriceProducts.find("milk").series_id
    assert_equal "APU0000703112", AveragePriceProducts.find("ground-beef").series_id

    excluded_series_ids = %w[
      APU0000703431
      APU0000704311
      APU0000707111
    ]
    assert_empty products.map(&:series_id) & excluded_series_ids
  end

  test "generated catalogs contain every configured product" do
    expected_slugs = AveragePriceProducts.all.map(&:slug)

    assert_equal expected_slugs, AveragePriceCatalog.all.map(&:slug)
    assert_equal expected_slugs, AveragePriceMonthlyCatalog.all.map(&:slug)
  end

  test "existing values and new product metadata remain available" do
    assert_equal 1.245, AveragePriceCatalog.find("gas").price_for(1980)
    assert_equal 4.433, AveragePriceCatalog.find("coffee").price_for(2020)
    assert_equal 0.134, AveragePriceMonthlyCatalog.find("electricity").price_for(2020, 1)
    assert_equal "US inflation calculator", calculator_label_for("electricity")
    assert_equal "Gas inflation calculator", calculator_label_for("diesel")
    assert_equal "Grocery inflation calculator", calculator_label_for("coffee")
  end

  private

  def calculator_label_for(slug)
    case AveragePriceProducts.find(slug).calculator
    when "gas" then "Gas inflation calculator"
    when "grocery" then "Grocery inflation calculator"
    else "US inflation calculator"
    end
  end
end
