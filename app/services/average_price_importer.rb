require "date"
require "json"
require "net/http"
require "tempfile"
require "uri"

class AveragePriceImporter
  class Error < StandardError; end

  BASE_URL = "https://download.bls.gov/pub/time.series/ap/".freeze
  SERIES_FILE = "ap.series".freeze
  DATA_FILES = %w[
    ap.data.1.HouseholdFuels
    ap.data.2.Gasoline
    ap.data.3.Food
  ].freeze
  SOURCE_NAME = "U.S. Bureau of Labor Statistics Average Price Data".freeze
  SOURCE_URL = "https://www.bls.gov/cpi/factsheets/average-prices.htm".freeze
  MIRROR_NAME = "BLS bulk time-series files (raw published monthly values)".freeze

  Result = Data.define(:annual_payload, :monthly_payload)

  def initialize(
    products: AveragePriceProducts.all,
    fetcher: nil,
    annual_path: Rails.root.join("db", "average_price_data.json"),
    monthly_path: Rails.root.join("db", "average_price_monthly_data.json"),
    updated_on: Date.current
  )
    @products = products
    @products_by_series_id = products.index_by(&:series_id)
    @fetcher = fetcher || BlsBulkFetcher.new
    @annual_path = annual_path
    @monthly_path = monthly_path
    @updated_on = updated_on
  end

  def refresh
    series_metadata = series_metadata_from(fetch(SERIES_FILE))
    observations = empty_observations

    DATA_FILES.each do |filename|
      add_observations(observations, fetch(filename), filename)
    end

    validate_observations!(observations)
    annual_payload = build_annual_payload(series_metadata, observations)
    monthly_payload = build_monthly_payload(series_metadata, observations)

    write_json_atomically(@annual_path, annual_payload)
    write_json_atomically(@monthly_path, monthly_payload)

    Result.new(annual_payload:, monthly_payload:)
  end

  private

  attr_reader :products, :products_by_series_id, :fetcher, :updated_on

  def fetch(filename)
    fetcher.call(filename)
  rescue Error
    raise
  rescue StandardError => error
    raise Error, "Unable to fetch #{filename}: #{error.message}"
  end

  def series_metadata_from(contents)
    metadata = {}

    each_tsv_row(contents) do |row|
      product = products_by_series_id[row.fetch("series_id")]
      next unless product

      unless row.fetch("area_code") == "0000"
        raise Error, "#{product.series_id} is not a U.S. city-average series"
      end
      if row.fetch("end_year").to_i < 2025
        raise Error, "#{product.series_id} has no observations in 2025 or later"
      end

      metadata[product.slug] = {
        "series_id" => product.series_id,
        "series_name" => short_series_name(row.fetch("series_title"))
      }
    end

    missing = products.map(&:slug) - metadata.keys
    raise Error, "Missing BLS series metadata for: #{missing.join(', ')}" if missing.any?

    metadata
  end

  def empty_observations
    products.to_h { |product| [ product.slug, {} ] }
  end

  def add_observations(observations, contents, filename)
    each_tsv_row(contents) do |row|
      product = products_by_series_id[row.fetch("series_id")]
      next unless product

      period = row.fetch("period")
      next unless period.match?(/\AM(0[1-9]|1[0-2])\z/)

      value = Float(row.fetch("value"), exception: false)
      next unless value

      year = row.fetch("year").to_i
      month = period.delete_prefix("M").to_i
      observations[product.slug][year] ||= {}

      if observations[product.slug][year].key?(month)
        raise Error, "Duplicate observation for #{product.series_id} in #{year}-#{format('%02d', month)} (#{filename})"
      end

      observations[product.slug][year][month] = value
    end
  end

  def validate_observations!(observations)
    missing = observations.filter_map { |slug, years| slug if years.empty? }
    raise Error, "No BLS observations found for: #{missing.join(', ')}" if missing.any?
  end

  def build_annual_payload(series_metadata, observations)
    payload(items: products.to_h do |product|
      years = observations.fetch(product.slug).sort.to_h.transform_values do |months|
        values = months.values
        (values.sum / values.size).round(3)
      end

      [
        product.slug,
        series_metadata.fetch(product.slug).merge("years" => years.transform_keys(&:to_s))
      ]
    end, mirror: "BLS bulk time-series files (annual mean of published monthly values)")
  end

  def build_monthly_payload(series_metadata, observations)
    payload(items: products.to_h do |product|
      months = observations.fetch(product.slug).sort.to_h.transform_values do |values|
        values.sort.to_h.transform_keys { |month| format("%02d", month) }
      end

      [
        product.slug,
        series_metadata.fetch(product.slug).merge("months" => months.transform_keys(&:to_s))
      ]
    end, mirror: MIRROR_NAME)
  end

  def payload(items:, mirror:)
    {
      "source" => SOURCE_NAME,
      "source_url" => SOURCE_URL,
      "mirror" => mirror,
      "last_updated" => updated_on.to_s,
      "items" => items
    }
  end

  def each_tsv_row(contents)
    lines = contents.each_line
    header = lines.next.split("\t").map(&:strip)

    lines.each do |line|
      values = line.split("\t", -1).map(&:strip)
      yield header.zip(values).to_h
    end
  rescue StopIteration
    raise Error, "BLS bulk file is empty"
  end

  def short_series_name(title)
    title.sub(/\s+in U\.S\. city average, average price, not seasonally adjusted\z/, "")
  end

  def write_json_atomically(path, payload)
    Tempfile.create([ path.basename.to_s, ".tmp" ], path.dirname) do |file|
      file.write(JSON.pretty_generate(payload))
      file.write("\n")
      file.flush
      file.fsync
      File.rename(file.path, path)
    end
  rescue SystemCallError => error
    raise Error, "Unable to write #{path}: #{error.message}"
  end

  class BlsBulkFetcher
    USER_AGENT = "FiatWatch/1.0 (+https://fiat.watch)".freeze

    def call(filename)
      uri = URI.join(BASE_URL, filename)
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = USER_AGENT

      response = Net::HTTP.start(
        uri.host,
        uri.port,
        use_ssl: true,
        open_timeout: 10,
        read_timeout: 60
      ) { |http| http.request(request) }

      unless response.is_a?(Net::HTTPSuccess)
        raise Error, "BLS returned HTTP #{response.code} for #{filename}"
      end

      response.body
    end
  end
end
