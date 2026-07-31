import { Controller } from "@hotwired/stimulus"
import {
  CategoryScale,
  Chart,
  Filler,
  LineController,
  LineElement,
  LinearScale,
  PointElement,
  Tooltip
} from "chart.js"

Chart.register(
  CategoryScale,
  Filler,
  LineController,
  LineElement,
  LinearScale,
  PointElement,
  Tooltip
)

const colors = {
  ink: "#13251c",
  primary: "#ffd03a",
  secondary: "#1f5a3d",
  grid: "rgba(19, 37, 28, 0.16)",
  fill: "rgba(31, 90, 61, 0.16)"
}

const currency = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2
})

const compactCurrency = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  notation: "compact",
  maximumFractionDigits: 1
})

export default class extends Controller {
  static targets = ["canvas"]
  static values = {
    highlightYear: Number,
    label: String,
    prices: Array,
    unit: String,
    years: Array
  }

  connect() {
    this.chart = new Chart(this.canvasTarget, {
      type: "line",
      data: {
        labels: this.yearsValue,
        datasets: [{
          label: this.hasLabelValue ? this.labelValue : "Equivalent price",
          data: this.pricesValue,
          backgroundColor: colors.fill,
          borderColor: colors.secondary,
          borderWidth: 4,
          cubicInterpolationMode: "monotone",
          fill: true,
          pointBackgroundColor: colors.primary,
          pointBorderColor: colors.ink,
          pointBorderWidth: (context) => this.isHighlighted(context.dataIndex) ? 3 : 2,
          pointHitRadius: 10,
          pointHoverRadius: 6,
          pointRadius: (context) => this.pointRadius(context.dataIndex)
        }]
      },
      options: {
        animation: {
          duration: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 650
        },
        interaction: {
          intersect: false,
          mode: "index"
        },
        maintainAspectRatio: false,
        responsive: true,
        plugins: {
          legend: {
            display: false
          },
          tooltip: {
            backgroundColor: colors.ink,
            bodyFont: {
              weight: "700"
            },
            callbacks: {
              label: (context) => this.tooltipLabel(context.parsed.y)
            },
            displayColors: false,
            padding: 12,
            titleFont: {
              weight: "900"
            }
          }
        },
        scales: {
          x: {
            border: {
              color: colors.ink,
              width: 2
            },
            grid: {
              display: false
            },
            ticks: {
              autoSkip: false,
              callback: (_value, index) => this.xAxisLabel(index),
              color: colors.ink,
              font: {
                weight: "700"
              },
              maxRotation: 0
            }
          },
          y: {
            border: {
              display: false
            },
            grid: {
              color: colors.grid
            },
            ticks: {
              callback: (value) => compactCurrency.format(value),
              color: colors.ink,
              font: {
                weight: "700"
              },
              maxTicksLimit: 5
            }
          }
        }
      }
    })
  }

  disconnect() {
    this.chart?.destroy()
  }

  pointRadius(index) {
    if (this.isHighlighted(index)) return 7
    if (index === 0 || index === this.pricesValue.length - 1) return 5
    return this.pricesValue.length <= 20 ? 2 : 0
  }

  xAxisLabel(index) {
    const lastIndex = this.yearsValue.length - 1
    const interval = Math.max(1, Math.ceil(lastIndex / 5))

    if (index === 0 || index === lastIndex || this.isHighlighted(index) || index % interval === 0) {
      return this.yearsValue[index]
    }

    return ""
  }

  isHighlighted(index) {
    return this.hasHighlightYearValue && this.yearsValue[index] === this.highlightYearValue
  }

  tooltipLabel(value) {
    const suffix = this.hasUnitValue ? ` ${this.unitValue}` : " equivalent price"
    return `${currency.format(value)}${suffix}`
  }
}
