import Foundation
import Testing
@testable import Stacks

/// Reading bank CSVs in the layouts banks actually use.
struct CSVImportTests {
    func ymd(_ d: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents(in: TimeZone.current, from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    @Test func signedAmountColumnWithNegativeSpending() throws {
        let csv = """
        Date,Description,Amount
        12/01/2026,COFFEE SHOP,-4.50
        12/02/2026,"PAYROLL, ACME",2500.00
        12/03/2026,GROCER,-82.10
        """
        let r = try CSVImport.parse(csv)
        #expect(r.spending.count == 2)
        #expect(r.spending[0].title == "COFFEE SHOP")
        #expect(r.spending[0].amount == 4.5)
        #expect(ymd(r.spending[1].date) == "2026-12-03")
        #expect(r.rows.first { !$0.isSpending }?.title == "PAYROLL, ACME")
    }

    @Test func debitAndCreditColumns() throws {
        let csv = """
        Transaction Date,Payee,Debit,Credit
        2026-11-30,Rent,980.00,
        2026-11-29,Refund,,12.00
        """
        let r = try CSVImport.parse(csv)
        #expect(r.spending.map(\.amount) == [980])
        #expect(r.rows.count == 2)
    }

    @Test func dayFirstDatesAndEuropeanNumbers() throws {
        let csv = """
        Datum;Omschrijving;Bedrag
        13/02/2026;Albert Heijn;-1.234,56
        01/03/2026;Koffie;-3,50
        """
        let r = try CSVImport.parse(csv)
        #expect(r.spending.count == 2)
        #expect(r.spending[0].amount == 1234.56)
        #expect(ymd(r.spending[0].date) == "2026-02-13")
        #expect(ymd(r.spending[1].date) == "2026-03-01")   // day first, because 13/02 rules out month first
    }

    @Test func readsStacksOwnExport() throws {
        let csv = "Date,Name,Note,Budget,Subcategory,Amount,Currency\n2026-12-01,Coffee,,Fun money,,4.50,USD\n"
        let r = try CSVImport.parse(csv)
        #expect(r.hasBudgetColumn)
        #expect(r.spending.first?.budgetName == "Fun money")
        #expect(r.spending.first?.amount == 4.5)
    }

    @Test func numbers() {
        #expect(CSVImport.number("$1,234.56") == 1234.56)
        #expect(CSVImport.number("(12.50)") == -12.5)
        #expect(CSVImport.number("12,50 €") == 12.5)
        #expect(CSVImport.number("") == nil)
    }

    @Test func missingColumnsAreReported() {
        #expect(throws: CSVImport.Failure.noDateColumn) { try CSVImport.parse("Name,Amount\nx,1\n") }
        #expect(throws: CSVImport.Failure.noAmountColumn) { try CSVImport.parse("Date,Name\n2026-01-01,x\n") }
    }
}
