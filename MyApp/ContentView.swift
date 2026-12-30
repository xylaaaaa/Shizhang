import SwiftUI
import Charts

enum LedgerStyle {
    static let ink = Color(red: 0.13, green: 0.19, blue: 0.18)
    static let secondary = Color(red: 0.46, green: 0.49, blue: 0.46)
    static let background = Color(red: 0.96, green: 0.96, blue: 0.93)
    static let green = Color(red: 0.24, green: 0.43, blue: 0.33)
    static let lime = Color(red: 0.83, green: 0.92, blue: 0.56)
}

extension EntryCategory {
    var color: Color {
        switch self {
        case .food: Color(red: 0.79, green: 0.46, blue: 0.26)
        case .coffee: Color(red: 0.56, green: 0.41, blue: 0.32)
        case .transport: Color(red: 0.35, green: 0.52, blue: 0.69)
        case .shopping: Color(red: 0.59, green: 0.46, blue: 0.66)
        case .home: Color(red: 0.57, green: 0.60, blue: 0.34)
        case .fun: Color(red: 0.78, green: 0.59, blue: 0.25)
        case .health: Color(red: 0.69, green: 0.40, blue: 0.45)
        case .other: Color(red: 0.47, green: 0.52, blue: 0.55)
        default: LedgerStyle.green
        }
    }
}

private struct EditorRoute: Identifiable {
    let id = UUID()
    var entry: LedgerEntry?
}

struct ContentView: View {
    @StateObject private var store = LedgerStore()
    @State private var month = Date()
    @State private var tab = 0
    @State private var filter = "全部"
    @State private var query = ""
    @State private var editor: EditorRoute?
    @State private var showingMonth = false
    @State private var statsKind: EntryKind = .expense
    private var monthly: [LedgerEntry] { LedgerSummary.entries(store.entries, in: month) }
    private var expenses: Int64 { LedgerSummary.total(monthly, kind: .expense) }
    private var income: Int64 { LedgerSummary.total(monthly, kind: .income) }
    private var visible: [LedgerEntry] {
        monthly.filter { e in
            (filter == "全部" || e.kind.title == filter) &&
            (query.isEmpty || e.note.localizedCaseInsensitiveContains(query) || e.category.title.contains(query))
        }
    }
    private var days: [Date] {
        Array(Set(visible.map { Calendar.current.startOfDay(for: $0.date) })).sorted(by: >)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    monthControl
                    if tab == 0 { overview; transactions } else { statistics }
                    Label("只在本机保存 · 无需登录", systemImage: "lock.shield")
                        .font(.caption).foregroundStyle(LedgerStyle.secondary)
                        .frame(maxWidth: .infinity).padding(.top, 4)
                }
                .padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 24)
                .frame(maxWidth: 680).frame(maxWidth: .infinity)
            }.scrollDismissesKeyboard(.interactively).id(tab)
        }
        .background(LedgerStyle.background).foregroundStyle(LedgerStyle.ink)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .sheet(item: $editor) { route in
            EntryEditor(store: store, existing: route.entry) { date in
                month = date; filter = "全部"; query = ""
            }
        }
        .sheet(isPresented: $showingMonth) { MonthPicker(month: $month) }
        .alert("账本提示", isPresented: Binding(get: { store.errorMessage != nil && editor == nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("知道了", role: .cancel) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .tint(LedgerStyle.green).preferredColorScheme(.light)
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }
    private var header: some View {
        HStack(spacing: 11) {
            Image(systemName: "leaf.fill").font(.system(size: 21)).foregroundStyle(LedgerStyle.lime)
                .frame(width: 44, height: 44).background(LedgerStyle.ink, in: RoundedRectangle(cornerRadius: 15))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("拾账").font(.system(size: 25, weight: .bold, design: .rounded))
                Text("把日子，记清楚。").font(.caption).foregroundStyle(LedgerStyle.secondary)
            }
            Spacer()
            Text(tab == 0 ? "我的小账本" : "每一笔，都有迹可循")
                .font(.caption).foregroundStyle(LedgerStyle.secondary)
        }.padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 22).frame(maxWidth: 724)
    }
    private var monthControl: some View {
        HStack(spacing: 4) {
            Button { showingMonth = true } label: {
                HStack(spacing: 8) {
                    Text(month, format: .dateTime.year().month(.wide)).font(.system(size: 22, weight: .semibold, design: .rounded))
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }.foregroundStyle(LedgerStyle.ink).frame(minHeight: 44)
            }.accessibilityLabel("选择月份").accessibilityValue(month.formatted(.dateTime.year().month(.wide)))
            Spacer()
            Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left").frame(width: 40, height: 44) }.accessibilityLabel("上个月")
            Button { shiftMonth(1) } label: { Image(systemName: "chevron.right").frame(width: 40, height: 44) }.accessibilityLabel("下个月")
        }
    }
    private var overview: some View {
        VStack(alignment: .leading, spacing: 23) {
            HStack {
                Label("本月支出", systemImage: "arrow.up.right").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                Spacer()
                Text("CNY").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(2)
                    .foregroundStyle(LedgerStyle.lime).padding(.horizontal, 11).padding(.vertical, 7)
                    .background(.white.opacity(0.08), in: Capsule())
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("¥").font(.system(size: 24, weight: .light))
                Text(Money.format(expenses, symbol: false)).font(.system(size: 43, weight: .medium, design: .rounded))
                    .monospacedDigit().minimumScaleFactor(0.45).lineLimit(1)
            }.foregroundStyle(.white)
            Rectangle().fill(.white.opacity(0.13)).frame(height: 1)
            HStack {
                summaryValue("本月收入", value: income, accent: true)
                Spacer()
                summaryValue("本月结余", value: income - expenses, accent: false)
                Spacer(minLength: 0)
            }
        }.padding(25).background {
            RoundedRectangle(cornerRadius: 28).fill(LedgerStyle.ink)
                .overlay(alignment: .trailing) {
                    Circle().stroke(.white.opacity(0.04), lineWidth: 28).frame(width: 210, height: 210).offset(x: 100, y: -35)
                }.clipShape(RoundedRectangle(cornerRadius: 28))
        }
    }
    private func summaryValue(_ title: String, value: Int64, accent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption).foregroundStyle(.white.opacity(0.63))
            Text(Money.format(value)).font(.system(size: 18, weight: .medium, design: .rounded)).monospacedDigit()
                .foregroundStyle(accent ? LedgerStyle.lime : .white).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
    private var transactions: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("收支明细").font(.title3.weight(.bold)); Spacer()
                Text("\(monthly.count) 笔记录").font(.caption).foregroundStyle(LedgerStyle.secondary)
            }
            if !monthly.isEmpty || !query.isEmpty {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(LedgerStyle.secondary)
                    TextField("搜索备注或分类", text: $query).font(.subheadline).accessibilityIdentifier("ledgerSearch")
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("清除搜索")
                    }
                }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 15))
                Picker("账单类型", selection: $filter) {
                    ForEach(["全部", "支出", "收入"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.segmented)
            }
            if visible.isEmpty { emptyState }
            else {
                ForEach(days, id: \.self) { day in
                    let entries = visible.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
                    VStack(spacing: 10) {
                        HStack {
                            Text(dayTitle(day)).font(.caption.weight(.medium)); Spacer()
                            Text("\(entries.count) 笔").font(.caption)
                        }.foregroundStyle(LedgerStyle.secondary)
                        VStack(spacing: 0) {
                            ForEach(entries) { entry in
                                Button { editor = EditorRoute(entry: entry) } label: { EntryRow(entry: entry) }.buttonStyle(.plain)
                                if entry.id != entries.last?.id { Divider().padding(.leading, 74) }
                            }
                        }.background(.white, in: RoundedRectangle(cornerRadius: 21))
                    }
                }
            }
        }
    }
    private var emptyState: some View {
        VStack(spacing: 13) {
            ZStack {
                Circle().fill(LedgerStyle.lime.opacity(0.27)).frame(width: 98, height: 98)
                Image(systemName: "text.book.closed.fill").font(.system(size: 43, weight: .light))
                    .rotationEffect(.degrees(-9)).foregroundStyle(LedgerStyle.green)
                Image(systemName: "plus.circle.fill").font(.system(size: 26)).symbolRenderingMode(.palette)
                    .foregroundStyle(LedgerStyle.green, .white).offset(x: 29, y: 26)
            }.padding(.bottom, 5).accessibilityHidden(true)
            Text(monthly.isEmpty ? "从一笔小记录开始" : "没有找到这笔账").font(.headline)
            Text(monthly.isEmpty ? "早餐、咖啡，或是今天的小确幸。\n让每一笔花费，都有自己的位置。" : "试试其他关键词，或切换收支类型。")
                .font(.subheadline).foregroundStyle(LedgerStyle.secondary).multilineTextAlignment(.center).lineSpacing(5)
            if monthly.isEmpty {
                Button { editor = EditorRoute() } label: {
                    Label("记下第一笔", systemImage: "plus").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 22).padding(.vertical, 13).background(LedgerStyle.lime, in: Capsule())
                }.padding(.top, 6)
            }
        }.frame(maxWidth: .infinity).padding(.vertical, 27)
    }
    private var statistics: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("钱都去了哪里").font(.title3.weight(.bold)); Spacer()
                Text("\(monthly.count) 笔").font(.caption).foregroundStyle(LedgerStyle.secondary)
            }
            Picker("统计类型", selection: $statsKind) {
                ForEach(EntryKind.allCases) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented)
            let totals = LedgerSummary.categories(monthly, kind: statsKind)
            let total = LedgerSummary.total(monthly, kind: statsKind)
            VStack(spacing: 24) {
                ZStack {
                    if totals.isEmpty {
                        Circle().stroke(LedgerStyle.background, lineWidth: 28).frame(width: 192, height: 192)
                    } else {
                        Chart(totals) { item in
                            SectorMark(angle: .value("金额", item.cents), innerRadius: .ratio(0.78), angularInset: totals.count > 1 ? 3 : 0)
                                .cornerRadius(5).foregroundStyle(item.category.color)
                        }.frame(height: 220).accessibilityHidden(true)
                    }
                    VStack(spacing: 7) {
                        Text("本月\(statsKind.title)").font(.caption).foregroundStyle(LedgerStyle.secondary)
                        Text(Money.format(total)).font(.system(size: 25, weight: .semibold, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: 165)
                        Text("\(totals.count) 个分类").font(.caption2).foregroundStyle(LedgerStyle.secondary)
                    }
                }.frame(height: 230)
                if totals.isEmpty {
                    Text("这个月还没有\(statsKind.title)记录\n记一笔，分类统计就会出现在这里。")
                        .font(.subheadline).foregroundStyle(LedgerStyle.secondary).multilineTextAlignment(.center).lineSpacing(5)
                } else {
                    ForEach(totals) { item in
                        HStack(spacing: 13) {
                            CategoryIcon(category: item.category, size: 40)
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Text(item.category.title).font(.subheadline.weight(.medium)); Spacer()
                                    Text(Money.format(item.cents)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                }
                                HStack(spacing: 12) {
                                    GeometryReader { geometry in
                                        Capsule().fill(item.category.color.opacity(0.10)).overlay(alignment: .leading) {
                                            Capsule().fill(item.category.color).frame(width: max(3, geometry.size.width * Double(item.cents) / Double(total)))
                                        }
                                    }.frame(height: 5)
                                    Text((Double(item.cents) / Double(total)).formatted(.percent.precision(.fractionLength(1))))
                                        .font(.caption2).foregroundStyle(LedgerStyle.secondary).frame(width: 47, alignment: .trailing)
                                }
                            }
                        }
                    }
                }
            }.padding(22).frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 25))
            HStack(spacing: 14) {
                Image(systemName: "sparkle").font(.title2).foregroundStyle(LedgerStyle.green)
                Text(totals.first.map { "\($0.category.title)是这个月最大的\(statsKind.title)分类。\n看见日常，慢慢找到自己的节奏。" } ?? "记账，是慢慢了解自己的过程。\n从今天开始就很好。")
                    .font(.subheadline).lineSpacing(5)
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(LedgerStyle.lime.opacity(0.25), in: RoundedRectangle(cornerRadius: 20))
        }
    }
    private var bottomBar: some View {
        HStack(spacing: 25) {
            tabButton("账本", symbol: "square.stack.3d.up", index: 0)
            Button { editor = EditorRoute() } label: {
                Label("记一笔", systemImage: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(LedgerStyle.ink)
                    .frame(maxWidth: .infinity).frame(height: 54).background(LedgerStyle.lime, in: Capsule())
            }.accessibilityIdentifier("addEntry")
            tabButton("统计", symbol: "chart.pie", index: 1)
        }.padding(.horizontal, 32).padding(.top, 13).padding(.bottom, 8)
            .frame(maxWidth: 680).frame(maxWidth: .infinity).background(.regularMaterial)
    }
    private func tabButton(_ title: String, symbol: String, index: Int) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.18)) { tab = index } } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 22, weight: tab == index ? .semibold : .regular))
                Text(title).font(.system(size: 11, weight: .medium))
            }.frame(width: 50, height: 54).foregroundStyle(tab == index ? LedgerStyle.green : LedgerStyle.secondary)
        }.accessibilityAddTraits(tab == index ? .isSelected : [])
    }
    private func shiftMonth(_ value: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: value, to: month) { month = next }
    }
    private func dayTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return (Calendar.current.isDateInToday(date) ? "今天 · " : "") + formatter.string(from: date)
    }
}

struct CategoryIcon: View {
    var category: EntryCategory
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: category.symbol).font(.system(size: size * 0.39, weight: .medium))
            .foregroundStyle(category.color).frame(width: size, height: size)
            .background(category.color.opacity(0.11), in: RoundedRectangle(cornerRadius: size * 0.32)).accessibilityHidden(true)
    }
}

private struct EntryRow: View {
    let entry: LedgerEntry
    var body: some View {
        HStack(spacing: 13) {
            CategoryIcon(category: entry.category)
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.note.isEmpty ? entry.category.title : entry.note).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(entry.category.title + " · " + entry.date.formatted(.dateTime.hour().minute()))
                    .font(.caption).foregroundStyle(LedgerStyle.secondary)
            }
            Spacer(minLength: 6)
            Text(entry.kind.sign + Money.format(entry.amountCents)).font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(entry.kind == .income ? LedgerStyle.green : LedgerStyle.ink)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }.padding(16).accessibilityElement(children: .combine).accessibilityHint("轻点编辑或删除这笔记录")
    }
}

private struct MonthPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var month: Date
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var number = 1
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                HStack(spacing: 0) {
                    Picker("年份", selection: $year) {
                        ForEach(min(2000, year - 1)...max(2100, year + 1), id: \.self) { Text(String($0) + "年").tag($0) }
                    }
                    Picker("月份", selection: $number) {
                        ForEach(1...12, id: \.self) { Text("\($0)月").tag($0) }
                    }
                }.pickerStyle(.wheel)
                Button("回到本月") { month = Date(); dismiss() }
            }.padding().navigationTitle("选择月份").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            if let date = Calendar.current.date(from: DateComponents(year: year, month: number, day: 1)) { month = date }
                            dismiss()
                        }
                    }
                }
        }.presentationDetents([.height(370)]).onAppear {
            year = Calendar.current.component(.year, from: month)
            number = Calendar.current.component(.month, from: month)
        }
    }
}

#Preview { ContentView() }
