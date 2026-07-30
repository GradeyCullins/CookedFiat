require "test_helper"
require "tmpdir"

class AveragePriceImporterTest < ActiveSupport::TestCase
  Product = AveragePriceProducts::Product
  DATA_HEADER = "series_id\tyear\tperiod\tvalue\tfootnote_codes\n".freeze
  SERIES_HEADER = "series_id\tarea_code\titem_code\tseries_title\tfootnote_codes\tbegin_year\tbegin_period\tend_year\tend_period\n".freeze

  test "rebuilds annual and monthly data from bulk files" do
    products = [
      Product.new(slug: "gas", series_id: "APU000074714", name: "gas", price_name: "gas", unit: "per gallon", calculator: "gas"),
      Product.new(slug: "flour", series_id: "APU0000701111", name: "flour", price_name: "flour", unit: "per pound", calculator: "grocery")
    ]
    files = base_files.merge(
      "ap.data.2.Gasoline" => DATA_HEADER + <<~TSV,
        APU000074714	2025	M01	3.100
        APU000074714	2025	M02	3.300
      TSV
      "ap.data.3.Food" => DATA_HEADER + <<~TSV
        APU0000701111	2025	M01	0.500
        APU0000701111	2025	M13	999.000
        APU0000701111	2025	M02	not-available
      TSV
    )

    Dir.mktmpdir do |directory|
      annual_path = Pathname(directory).join("annual.json")
      monthly_path = Pathname(directory).join("monthly.json")
      result = importer(products:, files:, annual_path:, monthly_path:).refresh

      assert_equal 3.2, result.annual_payload.dig("items", "gas", "years", "2025")
      assert_equal 0.5, result.annual_payload.dig("items", "flour", "years", "2025")
      assert_equal({ "01" => 3.1, "02" => 3.3 }, result.monthly_payload.dig("items", "gas", "months", "2025"))
      assert_equal "2026-07-26", result.annual_payload.fetch("last_updated")
      assert_equal result.annual_payload, JSON.parse(annual_path.read)
      assert_equal result.monthly_payload, JSON.parse(monthly_path.read)
    end
  end

  test "rejects a configured series without 2025 metadata" do
    product = Product.new(
      slug: "gas",
      series_id: "APU000074714",
      name: "gas",
      price_name: "gas",
      unit: "per gallon",
      calculator: "gas"
    )
    files = base_files
    files["ap.series"] = SERIES_HEADER + series_row(product.series_id, end_year: 2024)

    error = assert_raises(AveragePriceImporter::Error) do
      Dir.mktmpdir do |directory|
        importer(
          products: [ product ],
          files:,
          annual_path: Pathname(directory).join("annual.json"),
          monthly_path: Pathname(directory).join("monthly.json")
        ).refresh
      end
    end

    assert_match "no observations in 2025 or later", error.message
  end

  test "rejects missing observations without writing output" do
    product = Product.new(
      slug: "gas",
      series_id: "APU000074714",
      name: "gas",
      price_name: "gas",
      unit: "per gallon",
      calculator: "gas"
    )
    files = base_files

    Dir.mktmpdir do |directory|
      annual_path = Pathname(directory).join("annual.json")
      monthly_path = Pathname(directory).join("monthly.json")

      error = assert_raises(AveragePriceImporter::Error) do
        importer(products: [ product ], files:, annual_path:, monthly_path:).refresh
      end

      assert_match "No BLS observations found for: gas", error.message
      assert_not annual_path.exist?
      assert_not monthly_path.exist?
    end
  end

  test "wraps fetch failures with the bulk filename" do
    fetcher = ->(filename) { raise IOError, "offline" if filename == "ap.series" }

    error = assert_raises(AveragePriceImporter::Error) do
      AveragePriceImporter.new(products: [], fetcher:).refresh
    end

    assert_equal "Unable to fetch ap.series: offline", error.message
  end

  private

  def base_files
    {
      "ap.series" => SERIES_HEADER +
        series_row("APU000074714") +
        series_row("APU0000701111"),
      "ap.data.1.HouseholdFuels" => DATA_HEADER,
      "ap.data.2.Gasoline" => DATA_HEADER,
      "ap.data.3.Food" => DATA_HEADER
    }
  end

  def series_row(series_id, end_year: 2026)
    item_code = series_id.delete_prefix("APU0000")
    "#{series_id}\t0000\t#{item_code}\tExample product in U.S. city average, average price, not seasonally adjusted\t\t1980\tM01\t#{end_year}\tM06\n"
  end

  def importer(products:, files:, annual_path:, monthly_path:)
    AveragePriceImporter.new(
      products:,
      fetcher: ->(filename) { files.fetch(filename) },
      annual_path:,
      monthly_path:,
      updated_on: Date.new(2026, 7, 26)
    )
  end
end
