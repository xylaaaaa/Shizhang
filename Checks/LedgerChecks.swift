import Foundation

@main struct LedgerChecks {
    @MainActor static func main() throws {
        var count = 0
        func check(_ condition: @autoclosure () -> Bool, _ description: String) {
            precondition(condition(), description)
            count += 1
        }
        check(Money.parse("0.01") == 1, "One cent")
        check(Money.parse("0.1") == 10, "Tenths")
        check(Money.parse("12.34") == 1234, "Exact cents")
        check(Money.parse("99999999.99") == 9999999999, "Maximum amount")
        for invalid in ["0", "0.00", "-1", "1.001", "abc", "1..2", "100000000", "", "NaN"] {
            check(Money.parse(invalid) == nil, "Reject invalid amount: \(invalid)")
        }
        check(Money.parse(Money.edit(123456789)) == 123456789, "Edit round trip")
        check(Money.format(123456) == "¥1,234.56", "Currency format")
        check(Money.format(-101) == "¥-1.01", "Negative balance")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("ledger.json")
        let store = LedgerStore(fileURL: file)
        check(store.entries.isEmpty, "New ledger starts empty")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let october = calendar.date(from: DateComponents(year: 2026, month: 10, day: 28))!
        let september = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30))!
        var coffee = LedgerEntry(amountCents: 1850, category: .coffee, date: october, note: "测试咖啡")
        let salary = LedgerEntry(amountCents: 500000, category: .salary, date: october, note: "测试收入")
        let prior = LedgerEntry(amountCents: 999, category: .food, date: september, note: "上月")
        check(store.save(coffee), "Save expense")
        check(store.save(salary), "Save income")
        check(store.save(prior), "Save prior month")
        let monthly = LedgerSummary.entries(store.entries, in: october, calendar: calendar)
        check(monthly.count == 2, "Month excludes prior month")
        check(LedgerSummary.total(monthly, kind: .expense) == 1850, "Expense total")
        check(LedgerSummary.total(monthly, kind: .income) == 500000, "Income total")
        check(LedgerSummary.categories(monthly, kind: .expense).first?.cents == 1850, "Category total")
        let reloaded = LedgerStore(fileURL: file)
        check(reloaded.entries == store.entries, "Disk persistence after restart")
        coffee.amountCents = 2250
        check(reloaded.save(coffee), "Edit saved")
        check(reloaded.entries.count == 3, "Edit does not duplicate")
        check(LedgerStore(fileURL: file).entries.first(where: { $0.id == coffee.id })?.amountCents == 2250, "Edit persists")
        check(reloaded.delete(coffee), "Delete succeeds")
        check(!LedgerStore(fileURL: file).entries.contains(where: { $0.id == coffee.id }), "Delete persists")
        let corrupt = dir.appendingPathComponent("corrupt.json")
        let badData = Data("broken ledger".utf8)
        try badData.write(to: corrupt)
        let broken = LedgerStore(fileURL: corrupt)
        check(broken.errorMessage != nil, "Corruption reported")
        check(!broken.save(salary), "Corrupt ledger cannot be overwritten")
        let remaining = try Data(contentsOf: corrupt)
        check(remaining == badData, "Corrupt original preserved")
        let unreachable = LedgerStore(fileURL: file.appendingPathComponent("nested.json"))
        check(!unreachable.save(salary), "Write failure surfaced")
        check(unreachable.entries.isEmpty, "Failed write does not change state")
        let boundary = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let lastOctober = LedgerEntry(amountCents: 1, category: .food, date: boundary.addingTimeInterval(-1), note: "boundary")
        let firstNovember = LedgerEntry(amountCents: 1, category: .food, date: boundary, note: "boundary")
        check(LedgerSummary.entries([lastOctober, firstNovember], in: october, calendar: calendar).count == 1, "Local month boundary")
        print("PASS: \(count) checks — amounts, monthly totals, categories, persistence, edits, deletion, corrupt data and write failures")
    }
}
