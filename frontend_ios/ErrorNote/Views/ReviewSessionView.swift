import SwiftUI

/**
 * 错题复习页面
 * 对应 Web 端 pages/ReviewSession.tsx
 */
struct ReviewSessionView: View {
    @ObservedObject var appVM: AppViewModel
    @StateObject private var reviewVM = ReviewViewModel()

    @State private var showExportSheet = false

    var body: some View {
        Group {
            if appVM.selectedSubject == nil {
                ContentUnavailableView("请先选择科目", systemImage: "book.closed")
            } else if reviewVM.loading {
                ProgressView()
            } else if reviewVM.questionCount == 0 {
                ContentUnavailableView("暂无错题", systemImage: "tray")
            } else {
                reviewContent
            }
        }
        .navigationTitle("错题复习")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }
                Button { showExportSheet = true } label: { Image(systemName: "doc.richtext") }
            }
        }
        .task(id: loadKey) { await load() }
        .sheet(isPresented: $showExportSheet) {
            ExportPdfSheet(appVM: appVM)
        }
    }

    private var loadKey: String {
        "\(appVM.sessionKey)-\(appVM.selectedSubject ?? 0)-\(appVM.selectedQuestionType ?? 0)-\(reviewVM.source)"
    }

    @ViewBuilder
    private var reviewContent: some View {
        VStack(spacing: 12) {
            Text("换题后计时自动归零").font(.caption).foregroundStyle(.secondary)

            if !appVM.isAdmin {
                Picker("", selection: $reviewVM.source) {
                    Text("个人错题").tag(ReviewViewModel.Source.privateSource)
                    Text("公共错题").tag(ReviewViewModel.Source.publicSource)
                }
                .pickerStyle(.segmented)
            } else {
                TagView(text: "公共错题复习", color: .purple)
            }

            Text(filterHint).font(.caption).padding(8)
                .frame(maxWidth: .infinity).background(Color.blue.opacity(0.08))

            HStack {
                TagView(text: "\(reviewVM.currentIndex + 1) / \(reviewVM.questionCount)")
                Spacer()
                Label(formatElapsed(reviewVM.elapsedSeconds), systemImage: "timer")
                    .font(.title3.monospaced()).foregroundStyle(.blue)
                Button(reviewVM.showAnswer ? "隐藏答案" : "显示答案") {
                    reviewVM.toggleAnswer()
                }
                .buttonStyle(.borderedProminent)
            }

            ProgressView(value: Double(reviewVM.currentIndex + 1), total: Double(max(reviewVM.questionCount, 1)))

            ScrollView {
                VStack(spacing: 12) {
                    questionSection
                    answerSection
                }
            }

            HStack(spacing: 24) {
                Button { reviewVM.goPrev() } label: {
                    Label("上一题", systemImage: "chevron.left")
                }.disabled(reviewVM.currentIndex <= 0)
                Button { reviewVM.goNext() } label: {
                    Label("下一题", systemImage: "chevron.right")
                }.disabled(reviewVM.currentIndex >= reviewVM.questionCount - 1)
            }
            .padding(.bottom)
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var questionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("题目").font(.caption).foregroundStyle(.secondary)
            if let q = reviewVM.currentPrivate {
                HtmlContentView(content: q.title)
                if let note = q.personal_note {
                    VStack(alignment: .leading) {
                        Text("笔记：").fontWeight(.bold)
                        Text(note)
                    }.padding(8).background(Color.yellow.opacity(0.15))
                }
            } else if let q = reviewVM.currentPublic {
                HtmlContentView(content: q.title)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private var answerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("答案与解析").font(.caption).foregroundStyle(.secondary)
            if reviewVM.showAnswer {
                answerBody(title: currentQuestion?.questionTitle ?? "",
                           answer: currentQuestion?.questionAnswer,
                           analysis: currentQuestion?.questionAnalysis)
            } else {
                Text("点击「显示答案」查看").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .padding()
        .background(reviewVM.showAnswer ? Color.green.opacity(0.08) : Color.gray.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func answerBody(title: String, answer: String?, analysis: String?) -> some View {
        Text("答案").font(.caption2)
        if let answer {
            HtmlContentView(content: answer)
        } else {
            Text("（暂无答案）").foregroundStyle(.secondary)
        }
        if let analysis {
            Text("解析").font(.caption2).padding(.top, 4)
            HtmlContentView(content: analysis)
        }
    }

    private var currentQuestion: (any ReviewQuestion)? {
        if let q = reviewVM.currentPrivate { return q }
        if let q = reviewVM.currentPublic { return q }
        return nil
    }

    private var filterHint: String {
        var s = "当前筛选：科目 ID \(appVM.selectedSubject ?? 0)"
        if let qt = appVM.selectedQuestionType, qt > 0 { s += " · 题型 ID \(qt)" }
        else { s += " · 全部题型" }
        return s
    }

    private func load() async {
        await reviewVM.loadQuestions(isAdmin: appVM.isAdmin, subjectId: appVM.selectedSubject,
                                     questionTypeId: appVM.selectedQuestionType)
    }
}
