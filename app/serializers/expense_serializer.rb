class ExpenseSerializer < BaseSerializer
  def as_json(*)
    {
      id: record.id,
      description: record.description,
      amount: record.amount,
      spent_on: record.spent_on&.iso8601,
      menu_item_id: record.menu_item_id,
      menu_item_name: record.menu_item&.name,
      restaurant_name: record.menu_item&.restaurant&.name,
      created_at: record.created_at
    }
  end
end
