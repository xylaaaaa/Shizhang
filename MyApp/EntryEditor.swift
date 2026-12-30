import SwiftUI

struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LedgerStore
    let existing: LedgerEntry?
    let onSave: (Date) -> Void
    @State private var kind: EntryKind
    @State private var amount: String
    @State private var category: EntryCategory
    @State private var date: Date
    @State private var note: String
    @State private var confirmingDelete = false
    @State private var confirmingDiscard = false
    @FocusState private var focused: Field?
    private enum Field: Hashable { case amount, note }

    init(store: LedgerStore, existing: LedgerEntry?, onSave: @escaping (Date) -> Void) {
        self.store = store
        self.existing = existing
        self.onSave = onSave
        _kind = State(initialValue: existing?.kind ?? .expense)
        _amount = State(initialValue: existing.map { Money.edit($0.amountCents) } ?? "")
        _category = State(initialValue: existing?.category ?? .food)
        _date = State(initialValue: existing?.date ?? Date())
        _note = State(initialValue: existing?.note ?? "")
    }
    private var hasChanges: Bool {
        if let existing {
            return Money.parse(amount) != existing.amountCents || category != existing.category || date != existing.date || note != existing.note
        }
        return !amount.isEmpty || !note.isEmpty || category != .food
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Picker("收支类型", selection: $kind) {
                        ForEach(EntryKind.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                        .onChange(of: kind) { _, new in category = new == .expense ? .food : .salary }
                    amountCard
                    VStack(alignment: .leading, spacing: 17) {
                        sectionTitle("选择分类", subtitle: category.title)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 19) {
                            ForEach(EntryCategory.options(for: kind)) { option in
                                Button { category = option; focused = nil } label: {
                                    VStack(spacing: 8) {
                                        CategoryIcon(category: option, size: 49)
                                            .overlay { RoundedRectangle(cornerRadius: 16).stroke(category == option ? LedgerStyle.green : .clear, lineWidth: 2) }
                                        Text(option.title).font(.caption).foregroundStyle(category == option ? LedgerStyle.ink : LedgerStyle.secondary)
                                            .lineLimit(1).minimumScaleFactor(0.7)
                                    }.frame(maxWidth: .infinity).padding(.vertical, 3)
                                }.buttonStyle(.plain).accessibilityLabel(option.title)
                                    .accessibilityAddTraits(category == option ? .isSelected : [])
                            }
                        }
                    }
                    VStack(spacing: 0) {
                        DatePicker(selection: $date, displayedComponents: .date) {
                            Label("日期", systemImage: "calendar").font(.subheadline)
                        }.padding(17)
                        Divider().padding(.leading, 17)
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "text.alignleft").foregroundStyle(LedgerStyle.green).padding(.top, 3)
                            TextField("备注，记下这一笔的小故事", text: $note, axis: .vertical)
                                .font(.subheadline).lineLimit(1...3).focused($focused, equals: .note)
                                .accessibilityIdentifier("entryNote")
                                .onChange(of: note) { _, new in if new.count > 120 { note = String(new.prefix(120)) } }
                        }.padding(17)
                    }.background(.white, in: RoundedRectangle(cornerRadius: 20))
                    if existing != nil {
                        Button(role: .destructive) { focused = nil; confirmingDelete = true } label: {
                            Label("删除这笔记录", systemImage: "trash").font(.subheadline).frame(maxWidth: .infinity).padding(12)
                        }
                    }
                }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(LedgerStyle.background)
            .navigationTitle(existing == nil ? "记一笔" : "编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        focused = nil
                        if hasChanges { confirmingDiscard = true } else { dismiss() }
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("收起键盘") { focused = nil }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: save) {
                    HStack(spacing: 9) {
                        Image(systemName: "checkmark")
                        Text(existing == nil ? "保存这一笔" : "保存修改")
                    }.font(.headline).frame(maxWidth: .infinity).frame(height: 56)
                        .foregroundStyle(Money.parse(amount) == nil ? LedgerStyle.secondary : .white)
                        .background(Money.parse(amount) == nil ? Color.gray.opacity(0.12) : LedgerStyle.green, in: RoundedRectangle(cornerRadius: 18))
                }.disabled(Money.parse(amount) == nil).accessibilityIdentifier("saveEntry")
                    .padding(.horizontal, 22).padding(.vertical, 12).background(.regularMaterial)
            }
            .confirmationDialog("删除后无法恢复，确定删除这笔记录？", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("删除记录", role: .destructive) {
                    if let existing, store.delete(existing) { dismiss() }
                }
                Button("取消", role: .cancel) { }
            }
            .confirmationDialog("放弃尚未保存的修改？", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("放弃修改", role: .destructive) { dismiss() }
                Button("继续编辑", role: .cancel) { }
            }
            .alert("没有保存成功", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
                Button("知道了", role: .cancel) { store.errorMessage = nil }
            } message: { Text(store.errorMessage ?? "") }
        }
        .interactiveDismissDisabled(hasChanges)
        .presentationDragIndicator(.visible)
        .tint(LedgerStyle.green).foregroundStyle(LedgerStyle.ink)
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }
    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(kind == .expense ? "花了多少" : "收入多少").font(.subheadline).foregroundStyle(LedgerStyle.secondary)
                Spacer()
                Text("人民币 CNY").font(.caption).foregroundStyle(LedgerStyle.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("¥").font(.system(size: 29, weight: .light))
                TextField("0.00", text: $amount).keyboardType(.decimalPad)
                    .font(.system(size: 44, weight: .medium, design: .rounded))
                    .focused($focused, equals: .amount).accessibilityIdentifier("entryAmount")
                    .accessibilityLabel("金额").minimumScaleFactor(0.4)
                    .onChange(of: amount) { _, new in
                        let normalized = new.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "。", with: ".")
                        if normalized != new { amount = normalized }
                    }
            }
            Text(!amount.isEmpty && Money.parse(amount) == nil ? "请输入大于 0 的金额，最多两位小数、八位整数。" : "认真记下每一笔，慢慢过好每一天。")
                .font(.caption).foregroundStyle(!amount.isEmpty && Money.parse(amount) == nil ? .red : LedgerStyle.secondary)
        }.padding(22).background(.white, in: RoundedRectangle(cornerRadius: 24))
    }
    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Text(subtitle).font(.caption).foregroundStyle(LedgerStyle.secondary)
        }
    }
    private func save() {
        guard let cents = Money.parse(amount) else { return }
        let entry = LedgerEntry(id: existing?.id ?? UUID(), amountCents: cents, category: category, date: date, note: note.trimmingCharacters(in: .whitespacesAndNewlines))
        if store.save(entry) { onSave(date); dismiss() }
    }
}
