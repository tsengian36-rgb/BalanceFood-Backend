# Serializador mínimo: cada subclase define #as_json con los campos que se exponen.
# `viewer` es el usuario que hace la petición (nil si es anónimo); se usa para informar permisos.
class BaseSerializer
  def self.collection(records, **options)
    records.map { |record| new(record, **options).as_json }
  end

  def initialize(record, viewer: nil, **options)
    @record = record
    @viewer = viewer
    @options = options
  end

  private

  attr_reader :record, :viewer, :options
end
