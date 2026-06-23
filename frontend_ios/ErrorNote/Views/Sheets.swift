import SwiftUI
import UIKit

/**
 * 导入错题 Sheet
 * 对应 Web 端 components/AddQuestionModal.tsx（单题 + 批量文本/JSON）
 */
struct AddQuestionSheet: View {
    @ObservedObject var appVM: AppViewModel
    let onSuccess: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var tabIndex = 0
    @State private var subjectId: Int?
    @State private var typeId: Int?
    @State private var difficulty = 3
    @State private var questionTypes: [QuestionType] = []
    @State private var title = ""
    @State private var answer = ""
    @State private var analysis = ""
    @State private var personalNote = ""
    @State private var batchText = ""
    @State private var batchJson = ""
    @State private var loading = false
    @State private var errorMsg: String?
    @State private var successMsg: String?
    @State private var prefsLoaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    Picker("科目", selection: $subjectId) {
                        Text("选择科目").tag(Optional<Int>.none)
                        ForEach(appVM.subjects) { s in
                            Text("\(s.icon ?? "") \(s.name)").tag(Optional(s.id))
                        }
                    }
                    .onChange(of: subjectId) { _, newVal in
                        guard let sid = newVal else { return }
                        Task {
                            questionTypes = (try? await ErrorNoteRepository.shared.getQuestionTypes(subjectId: sid)) ?? []
                        }
                    }

                    Picker("题型", selection: $typeId) {
                        Text("选择题型").tag(Optional<Int>.none)
                        ForEach(questionTypes) { qt in
                            Text(qt.name).tag(Optional(qt.id))
                        }
                    }

                    Picker("难度", selection: $difficulty) {
                        ForEach(DifficultyConstants.options, id: \.0) { opt in
                            Text(opt.1).tag(opt.0)
                        }
                    }
                }

                Picker("", selection: $tabIndex) {
                    Text("单题添加").tag(0)
                    Text("批量导入").tag(1)
                }
                .pickerStyle(.segmented)

                if tabIndex == 0 {
                    Section("题目内容") {
                        TextField("题目 *", text: $title, axis: .vertical).lineLimit(3...8)
                        TextField("答案", text: $answer, axis: .vertical)
                        TextField("解析", text: $analysis, axis: .vertical)
                        TextField("个人笔记", text: $personalNote)
                    }
                } else {
                    Section("文本模式（--- 分隔）") {
                        TextEditor(text: $batchText).frame(minHeight: 100)
                    }
                    Section("JSON 数组") {
                        TextEditor(text: $batchJson).frame(minHeight: 80)
                    }
                }

                if let errorMsg {
                    Section { Text(errorMsg).foregroundStyle(.red) }
                }
                if let successMsg {
                    Section { Text(successMsg).foregroundStyle(.green) }
                }
            }
            .onAppear {
                guard !prefsLoaded else { return }
                let saved = AddQuestionPrefStore.load()
                subjectId = saved.subjectId ?? appVM.selectedSubject ?? appVM.subjects.first?.id
                difficulty = saved.difficulty
                if let sid = subjectId {
                    Task {
                        questionTypes = (try? await ErrorNoteRepository.shared.getQuestionTypes(subjectId: sid)) ?? []
                        if let tid = saved.questionTypeId, questionTypes.contains(where: { $0.id == tid }) {
                            typeId = tid
                        }
                    }
                }
                prefsLoaded = true
            }
            .navigationTitle("导入错题")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(loading ? "提交中…" : "保存") { Task { await submit() } }
                        .disabled(loading)
                }
            }
        }
    }

    private func submit() async {
        guard let sid = subjectId, let tid = typeId else {
            errorMsg = "请选择科目和题型"; return
        }
        loading = true
        errorMsg = nil
        successMsg = nil
        defer { loading = false }

        do {
            if tabIndex == 0 {
                guard hasContent(title) else { errorMsg = "请填写题目内容"; return }
                try await ErrorNoteRepository.shared.addPrivateWrong(AddPrivateWrongBody(
                    subject_id: sid, question_type_id: tid, title: title,
                    answer: answer.isEmpty ? nil : answer,
                    analysis: analysis.isEmpty ? nil : analysis,
                    difficulty: difficulty,
                    personal_note: personalNote.isEmpty ? nil : personalNote
                ))
            } else {
                let items: [BatchQuestionDraft]
                if !batchJson.isEmpty {
                    items = try parseBatchJson(batchJson)
                } else {
                    items = parseBatchText(batchText)
                }
                guard !items.isEmpty else { errorMsg = "没有可导入的有效题目"; return }
                _ = try await ErrorNoteRepository.shared.batchAddPrivateWrong(BatchAddPrivateWrongBody(
                    subject_id: sid, question_type_id: tid, difficulty: difficulty, items: items
                ))
            }
            AddQuestionPrefStore.save(subjectId: sid, questionTypeId: tid, difficulty: difficulty)
            title = ""; answer = ""; analysis = ""; personalNote = ""
            batchText = ""; batchJson = ""
            successMsg = "保存成功，可继续添加下一题"
            onSuccess()
        } catch {
            errorMsg = error.localizedDescription
        }
    }
}

/**
 * PDF 导出 Sheet
 * 对应 Web 端 components/ExportPdfModal.tsx
 */
struct ExportPdfSheet: View {
    @ObservedObject var appVM: AppViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var subjectId: Int?
    @State private var source = "private"
    @State private var questionTypeId = AppConstants.mixedQuestionType
    @State private var count = 10
    @State private var shuffle = false
    @State private var loading = false
    @State private var errorMsg: String?
    @State private var exportedURL: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("PDF 结构：前半部分为题目（无答案），后半部分统一附答案与解析。单次最多 50 题。")
                        .font(.caption)
                }

                Picker("科目", selection: $subjectId) {
                    ForEach(appVM.subjects) { s in
                        Text("\(s.icon ?? "") \(s.name)").tag(Optional(s.id))
                    }
                }

                if appVM.isAdmin {
                    Picker("错题来源", selection: $source) {
                        Text("公共错题").tag("public")
                    }
                } else {
                    Picker("错题来源", selection: $source) {
                        Text("个人错题").tag("private")
                        Text("公共错题").tag("public")
                        Text("混合").tag("mixed")
                    }
                }

                Stepper("导出数量: \(count)", value: $count, in: 1...50)
                Toggle("随机抽题", isOn: $shuffle)

                if let errorMsg {
                    Text(errorMsg).foregroundStyle(.red)
                }
            }
            .navigationTitle("导出错题 PDF")
            .onAppear {
                subjectId = appVM.selectedSubject ?? appVM.subjects.first?.id
                source = appVM.isAdmin ? "public" : "private"
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(loading ? "导出中…" : "导出") { Task { await export() } }
                        .disabled(loading || subjectId == nil)
                }
            }
            .sheet(item: $exportedURL) { url in
                ShareSheet(items: [url])
            }
        }
    }

    private func export() async {
        guard let sid = subjectId else { return }
        loading = true
        defer { loading = false }
        do {
            let data = try await ErrorNoteRepository.shared.exportPdf(ExportPdfParams(
                subject_id: sid,
                source: source,
                question_type_id: questionTypeId > 0 ? questionTypeId : nil,
                count: count,
                shuffle: shuffle
            ), isAdmin: appVM.isAdmin)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("错题导出_\(Int(Date().timeIntervalSince1970)).pdf")
            try data.write(to: url)
            exportedURL = url
        } catch {
            errorMsg = error.localizedDescription
        }
    }
}

/// UIActivityViewController 包装，用于分享 PDF
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
