require "json"

class AveragePriceCatalog
  DATA_PATH = Rails.root.join("db", "average_price_data.json")

  Item = Data.define(:slug, :name, :item_name, :question_name, :price_name, :unit, :calculator, :series_id, :series_name, :years) do
    def price_for(year)
      years.fetch(year.to_i)
    end

    def entries
      years.keys.sort.map { |year| [ year, years.fetch(year) ] }
    end

    def historical_label
      "Historical #{price_name} prices"
    end
  end

  class << self
    def source_name
      data.fetch("source")
    end

    def source_url
      data.fetch("source_url")
    end

    def mirror_name
      data.fetch("mirror")
    end

    def data
      @data ||= JSON.parse(File.read(DATA_PATH))
    end

    def find(slug)
      product = AveragePriceProducts.find(slug)
      item_data = items.fetch(slug)
      Item.new(
        slug: slug,
        name: product.name,
        item_name: product.name,
        question_name: product.name,
        price_name: product.price_name,
        unit: product.unit,
        calculator: product.calculator,
        series_id: item_data.fetch("series_id"),
        series_name: item_data.fetch("series_name"),
        years: item_data.fetch("years").transform_keys(&:to_i)
      )
    end

    def all
      AveragePriceProducts.all.map { |product| find(product.slug) }
    end

    def find_price(slug:, year:)
      item = find(slug)
      price = item.price_for(year)
      [ item, price ]
    rescue KeyError
      nil
    end

    def entries
      all.flat_map do |item|
        item.entries.map { |year, price| [ item, year, price ] }
      end
    end

    def reload!
      @data = nil
    end

    private

    def items
      data.fetch("items")
    end
  end
end
