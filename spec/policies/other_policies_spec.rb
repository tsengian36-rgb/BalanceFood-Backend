require "rails_helper"

RSpec.describe "Políticas de campus, platos, gastos y usuarios" do
  let(:student) { create(:student) }
  let(:merchant) { create(:merchant) }
  let(:admin) { create(:admin) }

  describe CampusPolicy do
    subject { described_class }

    permissions :create?, :update?, :destroy? do
      it { expect(subject).to permit(admin, Campus.new) }
      it { expect(subject).not_to permit(merchant, Campus.new) }
      it { expect(subject).not_to permit(student, Campus.new) }
    end
  end

  describe MenuItemPolicy do
    subject { described_class }

    let(:item) { create(:menu_item, restaurant: create(:restaurant, owner: merchant)) }

    permissions :create?, :update?, :destroy? do
      it("permite al dueño del local") { expect(subject).to permit(merchant, item) }
      it("niega a otro comercio") { expect(subject).not_to permit(create(:merchant), item) }
      it("niega al estudiante") { expect(subject).not_to permit(student, item) }
    end
  end

  describe ExpensePolicy do
    subject { described_class }

    let(:expense) { create(:expense, user: student) }

    permissions :update?, :destroy? do
      it { expect(subject).to permit(student, expense) }
      it { expect(subject).not_to permit(create(:student), expense) }
      it { expect(subject).not_to permit(admin, expense) }
    end

    permissions :show? do
      it("el admin puede ver gastos para soporte") { expect(subject).to permit(admin, expense) }
    end
  end

  describe UserPolicy do
    subject { described_class }

    permissions :index?, :update? do
      it { expect(subject).to permit(admin, student) }
      it { expect(subject).not_to permit(merchant, student) }
    end

    permissions :update? do
      it("un admin no puede cambiar su propio rol") { expect(subject).not_to permit(admin, admin) }
    end
  end
end
