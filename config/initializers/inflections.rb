# "campus" no se pluraliza correctamente por defecto (Rails genera "campus" o "campi").
ActiveSupport::Inflector.inflections(:en) do |inflect|
  inflect.irregular "campus", "campuses"
end
