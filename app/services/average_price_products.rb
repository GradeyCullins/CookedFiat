require "yaml"

class AveragePriceProducts
  DATA_PATH = Rails.root.join("config", "average_price_items.yml")
  CALCULATORS = %w[gas general grocery].freeze

  Product = Data.define(:slug, :series_id, :name, :price_name, :unit, :calculator) do
    def historical_label
      "Historical #{price_name} prices"
    end
  end

  class << self
    def all
      @all ||= load_products
    end

    def find(slug)
      products_by_slug.fetch(slug)
    end

    def find_by_series_id(series_id)
      products_by_series_id.fetch(series_id)
    end

    def reload!
      @all = nil
      @products_by_slug = nil
      @products_by_series_id = nil
    end

    private

    def load_products
      raw_products = YAML.safe_load_file(DATA_PATH, aliases: false)
      raise ArgumentError, "Average-price product manifest must be a mapping" unless raw_products.is_a?(Hash)

      products = raw_products.map do |slug, attributes|
        Product.new(
          slug: slug,
          series_id: attributes.fetch("series_id"),
          name: attributes.fetch("name"),
          price_name: attributes.fetch("price_name"),
          unit: attributes.fetch("unit"),
          calculator: attributes.fetch("calculator")
        )
      end

      validate!(products)
      products.freeze
    end

    def validate!(products)
      duplicate_slugs = duplicates(products.map(&:slug))
      duplicate_series_ids = duplicates(products.map(&:series_id))
      invalid_calculators = products.map(&:calculator).uniq - CALCULATORS

      raise ArgumentError, "Duplicate average-price slugs: #{duplicate_slugs.join(', ')}" if duplicate_slugs.any?
      raise ArgumentError, "Duplicate average-price series IDs: #{duplicate_series_ids.join(', ')}" if duplicate_series_ids.any?
      raise ArgumentError, "Unknown average-price calculators: #{invalid_calculators.join(', ')}" if invalid_calculators.any?
    end

    def duplicates(values)
      values.tally.select { |_value, count| count > 1 }.keys
    end

    def products_by_slug
      @products_by_slug ||= all.index_by(&:slug)
    end

    def products_by_series_id
      @products_by_series_id ||= all.index_by(&:series_id)
    end
  end
end
