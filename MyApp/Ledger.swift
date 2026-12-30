import Foundation
import Combine

enum EntryKind: String, Codable, CaseIterable, Identifiable {
    case expense, income
    var id: String { rawValue }
    var title: String { self == .expense ? "支出" : "收入" }
    var sign: String { self == .expense ? "−" : "+" }
}

enum EntryCategory: String, Codable, CaseIterable, Identifiable {
    case food, coffee, transport, shopping, home, fun, health, other
    case salary, bonus, gift, otherIncome

    var id: String { rawValue }
    var title: String {
        switch self {
        case .food: "餐饮"
        case .coffee: "咖啡茶饮"
        case .transport: "交通"
        case .shopping: "购物"
        case .home: "居家"
        case .fun: "娱乐"
        case .health: "健康"
        case .other: "其他支出"
        case .salary: "工资"
        case .bonus: "奖金"
        case .gift: "红包"
        case .otherIncome: "其他收入"
        }
    }
    var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .coffee: "cup.and.saucer.fill"
        case .transport: "tram.fill"
        case .shopping: "bag.fill"
        case .home: "house.fill"
        case .fun: "gamecontroller.fill"
        case .health: "cross.case.fill"
        case .other: "ellipsis"
        case .salary: "briefcase.fill"
        case .bonus: "star.fill"
        case .gift: "gift.fill"
        case .otherIncome: "plus.circle.fill"
        }
    }
    var kind: EntryKind {
        [.salary, .bonus, .gift, .otherIncome].contains(self) ? .income : .expense
    }
    static func options(for kind: EntryKind) -> [Self] {
        allCases.filter { $0.kind == kind }
    }
}

struct LedgerEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var amountCents: Int64
    var category: EntryCategory
    var date: Date
    var note: String
    var kind: EntryKind { category.kind }
}

enum Money {
    // Store integer cents; never add floating-point currency amounts.
    static func parse(_ input: String) -> Int64? {
        let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.range(of: #"^[0-9]{1,8}(\.[0-9]{0,2})?$"#, options: .regularExpression) != nil else { return nil }
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        guard let whole = Int64(parts[0]) else { return nil }
        let fraction = parts.count > 1 ? String(parts[1]) : ""
        let cents = whole * 100 + (Int64(fraction.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0)
        return cents > 0 ? cents : nil
    }

    static func edit(_ cents: Int64) -> String {
        "\(cents / 100)." + String(format: "%02lld", cents % 100)
    }

    static func format(_ cents: Int64, symbol: Bool = true) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let value = NSDecimalNumber(decimal: Decimal(cents) / 100)
        return (symbol ? "¥" : "") + (formatter.string(from: value) ?? "0.00")
    }
}

struct CategoryTotal: Identifiable {
    var category: EntryCategory
    var cents: Int64
    var id: String { category.id }
}

enum LedgerSummary {
    static func entries(_ entries: [LedgerEntry], in month: Date, calendar: Calendar = .current) -> [LedgerEntry] {
        entries.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }
    static func total(_ entries: [LedgerEntry], kind: EntryKind) -> Int64 {
        entries.filter { $0.kind == kind }.reduce(0) { $0 + $1.amountCents }
    }
    static func categories(_ entries: [LedgerEntry], kind: EntryKind) -> [CategoryTotal] {
        EntryCategory.options(for: kind).compactMap { category in
            let cents = entries.filter { $0.category == category }.reduce(Int64(0)) { $0 + $1.amountCents }
            return cents > 0 ? CategoryTotal(category: category, cents: cents) : nil
        }.sorted { $0.cents > $1.cents }
    }
}

@MainActor
final class LedgerStore: ObservableObject {
    @Published private(set) var entries: [LedgerEntry] = []
    @Published var errorMessage: String?
    private let fileURL: URL
    private var canWrite = true

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? URL.documentsDirectory.appendingPathComponent("shizhang-ledger.json")
        load()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let saved = try JSONDecoder().decode([LedgerEntry].self, from: Data(contentsOf: fileURL))
            guard Set(saved.map(\.id)).count == saved.count,
                  saved.allSatisfy({ $0.amountCents > 0 && $0.amountCents <= 9_999_999_999 }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            entries = saved
        } catch {
            canWrite = false
            errorMessage = "账本暂时无法读取，原文件已保留。请先备份应用数据后再重试，避免覆盖已有记录。"
        }
    }

    @discardableResult
    func save(_ entry: LedgerEntry) -> Bool {
        guard entry.amountCents > 0, entry.amountCents <= 9_999_999_999 else {
            errorMessage = "请输入大于 0 且不超过 99,999,999.99 的金额。"
            return false
        }
        var next = entries
        if let index = next.firstIndex(where: { $0.id == entry.id }) { next[index] = entry }
        else { next.append(entry) }
        return commit(next)
    }

    @discardableResult
    func delete(_ entry: LedgerEntry) -> Bool {
        commit(entries.filter { $0.id != entry.id })
    }

    private func commit(_ next: [LedgerEntry]) -> Bool {
        guard canWrite else {
            errorMessage = "原账本读取异常，已暂停写入以保护数据。请先备份应用数据。"
            return false
        }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(next).write(to: fileURL, options: .atomic)
            entries = next
            return true
        } catch {
            errorMessage = "没有保存成功，请检查设备剩余空间后重试。"
            return false
        }
    }
}
