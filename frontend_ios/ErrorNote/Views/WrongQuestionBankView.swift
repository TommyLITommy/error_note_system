import SwiftUI

/**
 * 错题库主页面
 * 对应 Web 端 pages/WrongQuestionBank.tsx
 */
struct WrongQuestionBankView: View {
    @ObservedObject var appVM: AppViewModel
    @StateObject private var bankVM = WrongBankViewModel()
    @Binding var selectedTab: MainTab

    @State private var showAddSheet = false
    @State private var showExportSheet = false
    @State private var detailPrivate: UserPrivateWrong?
    @State private var detailPublic: PublicWrongBank?
    @State private var detailIndex = 0

    var body: some View {
        VStack(spacing: 0) {
            // 顶部操作栏
            HStack {
                Text(appVM.isAdmin ? "公共错题库" : "错题库中心")
                    .font(.title2.bold())
                Spacer()
                Button("开始复习") { selectedTab = .review }
                Button { Task { await reload() } } label: { Image(systemName: "arrow.clockwise") }
                Button { showExportSheet = true } label: { Image(systemName: "doc.richtext") }
                if !appVM.isAdmin {
                    Button { showAddSheet = true } label: { Image(systemName: "plus") }
                }
            }
            .padding()

            // Tab（访客可见双 Tab）
            if !appVM.isAdmin {
                Picker("", selection: $bankVM.activeTab) {
                    Text("我的私有错题 (\(bankVM.privateTabCount))").tag(WrongBankViewModel.Tab.privateTab)
                    Text("全局公共错题 (\(bankVM.publicTabCount))").tag(WrongBankViewModel.Tab.publicTab)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .onChange(of: bankVM.activeTab) { _, _ in bankVM.currentPage = 1 }
            }

            // 提示
            Text(alertMessage)
                .font(.caption)
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(Color.blue.opacity(0.08))
                .padding(.horizontal)

            if bankVM.loading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                let isPrivate = !appVM.isAdmin && bankVM.activeTab == .privateTab
                let isEmpty = isPrivate ? bankVM.privateWrongs.isEmpty : bankVM.publicWrongs.isEmpty

                if isEmpty {
                    Spacer()
                    Text(isPrivate ? "暂无个人错题" : "暂无公共错题").foregroundStyle(.secondary)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if isPrivate {
                                ForEach(Array(bankVM.privateWrongs.enumerated()), id: \.element.id) { index, item in
                                    WrongQuestionCardView(
                                        displayIndex: (bankVM.currentPage - 1) * bankVM.pageSize + index + 1,
                                        title: item.title,
                                        difficulty: item.difficulty,
                                        subjectName: item.subject_name,
                                        typeName: item.question_type_name,
                                        isPrivate: true,
                                        collectCount: nil,
                                        source: item.source,
                                        personalNote: item.personal_note,
                                        showDelete: item.user_id == appVM.user?.id,
                                        showContribute: true,
                                        showCollect: false,
                                        onViewDetail: { detailPrivate = item; detailIndex = (bankVM.currentPage - 1) * bankVM.pageSize + index + 1 },
                                        onContribute: { Task { if await bankVM.contribute(item.question_id) { await reload() } } },
                                        onCollect: {},
                                        onDelete: { Task { if await bankVM.deletePrivate(item.id) { await reload() } } }
                                    )
                                }
                            } else {
                                ForEach(Array(bankVM.publicWrongs.enumerated()), id: \.element.id) { index, item in
                                    WrongQuestionCardView(
                                        displayIndex: (bankVM.currentPage - 1) * bankVM.pageSize + index + 1,
                                        title: item.title,
                                        difficulty: item.difficulty,
                                        subjectName: item.subject_name,
                                        typeName: item.question_type_name,
                                        isPrivate: false,
                                        collectCount: item.total_collect_count,
                                        source: nil,
                                        personalNote: nil,
                                        showDelete: appVM.isAdmin,
                                        showContribute: false,
                                        showCollect: !appVM.isAdmin,
                                        onViewDetail: { detailPublic = item; detailIndex = (bankVM.currentPage - 1) * bankVM.pageSize + index + 1 },
                                        onContribute: {},
                                        onCollect: { Task { if await bankVM.collect(item.question_id) { await reload() } } },
                                        onDelete: { Task { if await bankVM.deletePublic(item.id) { await reload() } } }
                                    )
                                }
                            }
                        }
                        .padding()
                    }

                    // 分页
                    HStack {
                        Button("上一页") {
                            if bankVM.currentPage > 1 { bankVM.currentPage -= 1 }
                        }.disabled(bankVM.currentPage <= 1)
                        Text("第 \(bankVM.currentPage) 页 / 共 \(bankVM.totalCount) 条")
                        Button("下一页") {
                            if bankVM.currentPage * bankVM.pageSize < bankVM.totalCount { bankVM.currentPage += 1 }
                        }.disabled(bankVM.currentPage * bankVM.pageSize >= bankVM.totalCount)
                    }
                    .padding()
                }
            }
        }
        .task(id: reloadKey) { await reload() }
        .alert("提示", isPresented: Binding(
            get: { bankVM.message != nil },
            set: { if !$0 { bankVM.message = nil } }
        )) {
            Button("确定") { bankVM.message = nil }
        } message: {
            Text(bankVM.message ?? "")
        }
        .sheet(isPresented: $showAddSheet) {
            AddQuestionSheet(appVM: appVM) { Task { await reload() } }
        }
        .sheet(isPresented: $showExportSheet) {
            ExportPdfSheet(appVM: appVM)
        }
        .sheet(item: $detailPrivate) { item in
            QuestionDetailSheet(title: item.title, answer: item.answer, analysis: item.analysis,
                                difficulty: item.difficulty, subjectName: item.subject_name,
                                typeName: item.question_type_name, questionId: item.question_id,
                                displayIndex: detailIndex, personalNote: item.personal_note)
        }
        .sheet(item: $detailPublic) { item in
            QuestionDetailSheet(title: item.title, answer: item.answer, analysis: item.analysis,
                                difficulty: item.difficulty, subjectName: item.subject_name,
                                typeName: item.question_type_name, questionId: item.question_id,
                                displayIndex: detailIndex, personalNote: nil)
        }
    }

    private var reloadKey: String {
        "\(appVM.sessionKey)-\(appVM.selectedSubject ?? 0)-\(appVM.selectedQuestionType ?? 0)-\(bankVM.activeTab)-\(bankVM.currentPage)"
    }

    private var alertMessage: String {
        if appVM.isAdmin { return "管理员仅管理公共错题库" }
        if bankVM.activeTab == .privateTab { return "私有错题库为个人资产，可贡献到公共库" }
        return "访客无法删除公共错题；可使用「划归」加入个人库"
    }

    private func reload() async {
        let tab = appVM.isAdmin ? WrongBankViewModel.Tab.publicTab : bankVM.activeTab
        await bankVM.loadList(isAdmin: appVM.isAdmin, subjectId: appVM.selectedSubject,
                              questionTypeId: appVM.selectedQuestionType, tab: tab, page: bankVM.currentPage)
        await bankVM.loadTabCounts(subjectId: appVM.selectedSubject, questionTypeId: appVM.selectedQuestionType, isAdmin: appVM.isAdmin)
        appVM.refreshTypeCounts()
    }
}

/// 题目详情 Sheet，对应 QuestionDetailModal.tsx
struct QuestionDetailSheet: View {
    let title: String
    let answer: String?
    let analysis: String?
    let difficulty: Int
    let subjectName: String?
    let typeName: String?
    let questionId: Int
    let displayIndex: Int
    let personalNote: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        TagView(text: "第 \(displayIndex) 题")
                        TagView(text: "ID \(questionId)")
                        TagView(text: DifficultyConstants.labels[safe: difficulty] ?? "未知")
                    }
                    Group {
                        Text("题目").font(.caption).foregroundStyle(.secondary)
                        HtmlContentView(content: title)
                        if let answer {
                            Text("答案").font(.caption).foregroundStyle(.secondary)
                            HtmlContentView(content: answer)
                        }
                        if let analysis {
                            Text("解析").font(.caption).foregroundStyle(.secondary)
                            HtmlContentView(content: analysis)
                        }
                        if let note = personalNote {
                            Text("个人笔记").font(.caption.bold()).foregroundStyle(.orange)
                            Text(note)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("题目详情")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("关闭") { dismiss() } } }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
