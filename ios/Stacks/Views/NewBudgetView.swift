import SwiftData
import SwiftUI

struct NewBudgetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(IncomeStore.key) private var income: Double = 0

    @State private var category: BudgetCategory = .expenses
    @State private var name = ""
    @State private var limitText = ""
    @State private var incomeText = ""

    private var limit: Double? { limitText.moneyValue }
    private var newIncome: Double? {
        guard let v = incomeText.moneyValue, v > 0 else { return nil }
        return v
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TitleText(text: "New budget", size: 26)

                if income <= 0 {
                    incomePrompt
                } else {
                    templates
                }

                Text("Custom").font(Look.font(13)).foregroundStyle(Look.heading).padding(.top, 8)
                CategoryChips(selection: $category)
                InputField(placeholder: "Name (\(category.title))", text: $name)
                InputField(placeholder: "Monthly limit", text: $limitText, keyboard: .decimalPad)
                if let limit, income > 0 {
                    Text("That's \(Int((limit / income * 100).rounded()))% of your income.")
                        .font(Look.font(12, weight: .semibold))
                        .foregroundStyle(Look.heading)
                }
                Button("Create") {
                    guard let limit else { return }
                    let trimmed = name.trimmingCharacters(in: .whitespaces)
                    context.insert(Budget(name: trimmed.isEmpty ? category.title : trimmed, category: category, limit: limit))
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(limit == nil || (limit ?? 0) <= 0)
            }
            .padding(16)
        }
    }

    private var incomePrompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Templates need income").font(Look.font(13)).foregroundStyle(Look.ink)
            Text("Enter your monthly income and templates will split it for you.")
                .font(Look.font(12, weight: .semibold)).foregroundStyle(Look.dim).sentence()
            InputField(placeholder: "Monthly income", text: $incomeText, keyboard: .decimalPad)
            Button("Set income") {
                if let newIncome { income = newIncome }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(newIncome == nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Templates").font(Look.font(13)).foregroundStyle(Look.heading)
            ForEach(BudgetTemplate.all) { template in
                Button {
                    template.apply(in: context, income: income)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(template.name).font(Look.font(15)).foregroundStyle(Look.warn)
                            Spacer()
                            Text(template.items.map { "\($0.1)" }.joined(separator: "/"))
                                .font(Look.font(12)).foregroundStyle(Look.ink)
                        }
                        Text(template.blurb).font(Look.font(12, weight: .semibold)).foregroundStyle(Look.dim)
                        ForEach(template.items, id: \.0) { category, percent in
                            HStack {
                                Image(systemName: category.icon).foregroundStyle(category.color).iconSlot(20)
                                Text(category.title).font(Look.font(11)).foregroundStyle(Look.ink)
                                Spacer()
                                Text(template.limit(for: percent, income: income).money)
                                    .font(Look.font(11)).foregroundStyle(Look.dim)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct CategoryChips: View {
    @Binding var selection: BudgetCategory

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BudgetCategory.allCases) { cat in
                    Chip(label: cat.title, icon: cat.icon, on: selection == cat, color: cat.color) { selection = cat }
                }
            }
            .padding(.trailing, 4)
        }
    }
}

