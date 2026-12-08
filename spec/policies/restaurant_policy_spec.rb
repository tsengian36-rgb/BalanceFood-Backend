require "rails_helper"

RSpec.describe RestaurantPolicy do
  subject { described_class }

  let(:owner) { create(:merchant) }
  let(:other_merchant) { create(:merchant) }
  let(:student) { create(:student) }
  let(:admin) { create(:admin) }
  let(:restaurant) { create(:restaurant, owner: owner) }

  permissions :index?, :show? do
    it("permite a visitantes anónimos") { expect(subject).to permit(nil, restaurant) }
  end

  permissions :create? do
    it { expect(subject).to permit(owner, Restaurant.new) }
    it { expect(subject).to permit(admin, Restaurant.new) }
    it { expect(subject).not_to permit(student, Restaurant.new) }
    it { expect(subject).not_to permit(nil, Restaurant.new) }
  end

  permissions :update?, :destroy? do
    it("permite al comercio dueño") { expect(subject).to permit(owner, restaurant) }
    it("permite al administrador") { expect(subject).to permit(admin, restaurant) }
    it("niega a otro comercio") { expect(subject).not_to permit(other_merchant, restaurant) }
    it("niega al estudiante") { expect(subject).not_to permit(student, restaurant) }
  end

  describe "Scope (mis locales)" do
    it "entrega al comercio solo sus locales y al admin todos" do
      mine = create(:restaurant, owner: owner)
      create(:restaurant, owner: other_merchant)

      expect(described_class::Scope.new(owner, Restaurant).resolve).to contain_exactly(mine)
      expect(described_class::Scope.new(admin, Restaurant).resolve.count).to eq(2)
      expect(described_class::Scope.new(student, Restaurant).resolve).to be_empty
    end
  end
end
