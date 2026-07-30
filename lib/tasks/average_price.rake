namespace :average_price do
  desc "Rebuild BLS average-price annual and monthly data from the bulk time-series files."
  task refresh: :environment do
    puts "Fetching #{AveragePriceProducts.all.size} BLS average-price series..."

    result = AveragePriceImporter.new.refresh
    AveragePriceCatalog.reload!
    AveragePriceMonthlyCatalog.reload!

    result.annual_payload.fetch("items").each do |slug, item|
      years = item.fetch("years").keys.map(&:to_i).sort
      month_count = result.monthly_payload.dig("items", slug, "months").values.sum(&:size)
      puts "#{slug}: #{years.size} years (#{years.first}-#{years.last}), #{month_count} months"
    end
  rescue AveragePriceImporter::Error => error
    abort "BLS average-price import failed: #{error.message}"
  end

  desc "Show the year range currently bundled per average-price item."
  task status: :environment do
    AveragePriceCatalog.all.each do |item|
      years = item.years.keys.sort
      puts "#{item.slug}: #{years.size} years (#{years.first}-#{years.last})"
    end
  end
end
