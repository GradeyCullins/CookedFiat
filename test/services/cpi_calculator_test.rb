require "test_helper"

class CpiCalculatorTest < ActiveSupport::TestCase
  test "price history follows the calculation span and matches its endpoints" do
    result = CpiCalculator.convert(amount: 100, from_year: 2020, to_year: 2023)
    history = result.price_history

    assert_equal [ 2020, 2021, 2022, 2023 ], history.pluck(:year)
    assert_in_delta result.amount, history.first.fetch(:price)
    assert_in_delta result.converted, history.last.fetch(:price)
  end

  test "price history follows a backward calculation" do
    result = CpiCalculator.convert(amount: 100, from_year: 2023, to_year: 2020)

    assert_equal [ 2023, 2022, 2021, 2020 ], result.price_history.pluck(:year)
  end
end
