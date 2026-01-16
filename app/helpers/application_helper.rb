module ApplicationHelper
  # Returns Tailwind CSS classes for tax regime badges
  def tax_regime_badge_class(tax_regime)
    case tax_regime.to_s
    when "simples_nacional"
      "bg-green-100 text-green-800"
    when "lucro_presumido"
      "bg-blue-100 text-blue-800"
    when "lucro_real"
      "bg-purple-100 text-purple-800"
    else
      "bg-gray-100 text-gray-800"
    end
  end
end
