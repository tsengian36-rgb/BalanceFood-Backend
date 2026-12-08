# Utilidades de días hábiles (lunes a viernes) usadas por el recomendador y el resumen mensual.
module BusinessCalendar
  module_function

  def business_day?(date)
    !date.saturday? && !date.sunday?
  end

  # Días hábiles desde `date` (incluido) hasta fin de mes.
  def remaining_in_month(date)
    (date..date.end_of_month).count { |d| business_day?(d) }
  end

  # Días hábiles desde el inicio del mes hasta `date` (incluido).
  def elapsed_in_month(date)
    (date.beginning_of_month..date).count { |d| business_day?(d) }
  end

  # Fechas hábiles posteriores a `date` dentro del mismo mes.
  def upcoming_in_month(date)
    ((date + 1)..date.end_of_month).select { |d| business_day?(d) }
  end
end
