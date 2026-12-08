class UserSerializer < BaseSerializer
  def as_json(*)
    {
      id: record.id,
      name: record.name,
      email: record.email,
      role: record.role,
      monthly_allowance: record.monthly_allowance,
      balance: record.balance_for,
      created_at: record.created_at
    }
  end
end
