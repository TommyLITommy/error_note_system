import Foundation
import Combine

/**
 * 全局应用状态
 * 对应 Web 端 AuthContext + QuestionFilterContext 的合并
 */
@MainActor
final class AppViewModel: ObservableObject {
    // MARK: - 认证
    @Published var user: CurrentUser?
    @Published var authLoading = true
    /// 切换 Token 时递增，触发子页面刷新（对应 sessionKey）
    @Published var sessionKey = 0

    var isAdmin: Bool { user?.isAdmin == true }

    // MARK: - 筛选
    @Published var selectedSubject: Int?
    @Published var selectedQuestionType: Int? = 0
    @Published var subjects: [Subject] = []
    @Published var questionTypes: [QuestionType] = []
    @Published var typesLoading = false
    @Published var typeCountVersion = 0

    // MARK: - 全局提示
    @Published var toastMessage: String?

    private let repo = ErrorNoteRepository.shared

    init() {
        APIClient.shared.loadSavedToken()
        Task { await bootstrap() }
    }

    /// 启动时加载用户与科目
    private func bootstrap() async {
        await refreshUser()
        await loadSubjects()
    }

    func refreshUser() async {
        authLoading = true
        user = try? await repo.getMe()
        authLoading = false
    }

    /// 切换 Token，对应 AuthContext.switchToken
    func switchToken(_ token: String) {
        APIClient.shared.saveToken(token)
        sessionKey += 1
        Task {
            await refreshUser()
            if let sid = selectedSubject {
                await loadQuestionTypes(subjectId: sid)
            }
        }
    }

    func loadSubjects() async {
        do {
            subjects = try await repo.getSubjects()
            if selectedSubject == nil, let first = subjects.first {
                onSubjectChange(first.id)
            }
        } catch {
            toastMessage = error.localizedDescription
        }
    }

    func onSubjectChange(_ subjectId: Int) {
        selectedSubject = subjectId
        selectedQuestionType = 0
        Task { await loadQuestionTypes(subjectId: subjectId) }
    }

    func onQuestionTypeChange(_ typeId: Int) {
        selectedQuestionType = typeId
    }

    func loadQuestionTypes(subjectId: Int) async {
        typesLoading = true
        do {
            questionTypes = try await repo.getQuestionTypes(subjectId: subjectId)
        } catch {
            toastMessage = error.localizedDescription
        }
        typesLoading = false
    }

    func createQuestionType(name: String, description: String? = nil) {
        guard let sid = selectedSubject else { return }
        Task {
            do {
                let qt = try await repo.createQuestionType(subjectId: sid, name: name, description: description)
                toastMessage = "题型已创建"
                await loadQuestionTypes(subjectId: sid)
                selectedQuestionType = qt.id
            } catch {
                toastMessage = error.localizedDescription
            }
        }
    }

    func renameQuestionType(typeId: Int, name: String) {
        guard let sid = selectedSubject else { return }
        Task {
            do {
                try await repo.updateQuestionType(typeId: typeId, subjectId: sid, name: name)
                toastMessage = "题型已更新"
                await loadQuestionTypes(subjectId: sid)
            } catch {
                toastMessage = error.localizedDescription
            }
        }
    }

    func deleteQuestionType(typeId: Int) {
        guard let sid = selectedSubject else { return }
        Task {
            do {
                try await repo.deleteQuestionType(typeId: typeId, subjectId: sid)
                toastMessage = "题型已删除"
                if selectedQuestionType == typeId { selectedQuestionType = 0 }
                await loadQuestionTypes(subjectId: sid)
            } catch {
                toastMessage = error.localizedDescription
            }
        }
    }

    func refreshTypeCounts() {
        typeCountVersion += 1
        if let sid = selectedSubject {
            Task { await loadQuestionTypes(subjectId: sid) }
        }
    }
}

/**
 * 错题库页面状态
 * 对应 pages/WrongQuestionBank.tsx
 */
@MainActor
final class WrongBankViewModel: ObservableObject {
    enum Tab: String, CaseIterable { case privateTab = "private", publicTab = "public" }

    @Published var activeTab: Tab = .privateTab
    @Published var privateWrongs: [UserPrivateWrong] = []
    @Published var publicWrongs: [PublicWrongBank] = []
    @Published var loading = false
    @Published var currentPage = 1
    @Published var totalCount = 0
    @Published var privateTabCount = 0
    @Published var publicTabCount = 0
    @Published var message: String?

    let pageSize = AppConstants.pageSize
    private let repo = ErrorNoteRepository.shared

    func loadList(isAdmin: Bool, subjectId: Int?, questionTypeId: Int?, tab: Tab, page: Int) async {
        loading = true
        let qtid = (questionTypeId ?? 0) > 0 ? questionTypeId : nil
        let skip = (page - 1) * pageSize
        let effectiveTab: Tab = isAdmin ? .publicTab : tab

        do {
            if effectiveTab == .privateTab {
                let result = try await repo.getPrivateWrongList(subjectId: subjectId, questionTypeId: qtid, skip: skip, limit: pageSize)
                privateWrongs = result.list
                totalCount = result.total
                privateTabCount = result.total
            } else {
                let result = try await repo.getPublicWrongList(subjectId: subjectId, questionTypeId: qtid, skip: skip, limit: pageSize)
                publicWrongs = result.list
                totalCount = result.total
                publicTabCount = result.total
            }
        } catch {
            message = error.localizedDescription
        }
        loading = false
    }

    func loadTabCounts(subjectId: Int?, questionTypeId: Int?, isAdmin: Bool) async {
        let qtid = (questionTypeId ?? 0) > 0 ? questionTypeId : nil
        do {
            if isAdmin {
                let r = try await repo.getPublicWrongList(subjectId: subjectId, questionTypeId: qtid, skip: 0, limit: 1)
                publicTabCount = r.total
            } else {
                let priv = try await repo.getPrivateWrongList(subjectId: subjectId, questionTypeId: qtid, skip: 0, limit: 1)
                privateTabCount = priv.total
                let pub = try await repo.getPublicWrongList(subjectId: subjectId, questionTypeId: qtid, skip: 0, limit: 1)
                publicTabCount = pub.total
            }
        } catch { /* 静默失败 */ }
    }

    func contribute(_ questionId: Int) async -> Bool {
        do {
            try await repo.contributeToPublic(questionId: questionId)
            message = "已成功贡献到公共错题库"
            return true
        } catch { message = error.localizedDescription; return false }
    }

    func collect(_ questionId: Int) async -> Bool {
        do {
            try await repo.collectToPrivate(questionId: questionId)
            message = "已成功划归到个人错题库"
            return true
        } catch { message = error.localizedDescription; return false }
    }

    func deletePrivate(_ wrongId: Int) async -> Bool {
        do {
            try await repo.deletePrivateWrong(wrongId: wrongId)
            message = "个人错题已删除"
            return true
        } catch { message = error.localizedDescription; return false }
    }

    func deletePublic(_ wrongId: Int) async -> Bool {
        do {
            try await repo.deletePublicWrong(wrongId: wrongId)
            message = "已从公共错题库移除"
            return true
        } catch { message = error.localizedDescription; return false }
    }
}

/**
 * 复习页面状态
 * 对应 pages/ReviewSession.tsx + hooks/useQuestionTimer.ts
 */
@MainActor
final class ReviewViewModel: ObservableObject {
    enum Source: String, CaseIterable { case privateSource = "private", publicSource = "public" }

    @Published var source: Source = .privateSource
    @Published var privateQuestions: [UserPrivateWrong] = []
    @Published var publicQuestions: [PublicWrongBank] = []
    @Published var loading = false
    @Published var currentIndex = 0
    @Published var showAnswer = false
    @Published var elapsedSeconds = 0

    private var timerTask: Task<Void, Never>?
    private let repo = ErrorNoteRepository.shared

    var questionCount: Int {
        source == .privateSource ? privateQuestions.count : publicQuestions.count
    }

    var currentPrivate: UserPrivateWrong? {
        guard source == .privateSource, currentIndex < privateQuestions.count else { return nil }
        return privateQuestions[currentIndex]
    }

    var currentPublic: PublicWrongBank? {
        guard source == .publicSource, currentIndex < publicQuestions.count else { return nil }
        return publicQuestions[currentIndex]
    }

    func loadQuestions(isAdmin: Bool, subjectId: Int?, questionTypeId: Int?) async {
        guard let subjectId else { return }
        loading = true
        stopTimer()
        let qtid = (questionTypeId ?? 0) > 0 ? questionTypeId : nil
        let effectiveSource: Source = isAdmin ? .publicSource : source

        do {
            if effectiveSource == .privateSource {
                let r = try await repo.getPrivateWrongList(subjectId: subjectId, questionTypeId: qtid, skip: 0, limit: AppConstants.reviewLimit)
                privateQuestions = r.list
            } else {
                let r = try await repo.getPublicWrongList(subjectId: subjectId, questionTypeId: qtid, skip: 0, limit: AppConstants.reviewLimit)
                publicQuestions = r.list
            }
        } catch {
            privateQuestions = []
            publicQuestions = []
        }
        currentIndex = 0
        showAnswer = false
        elapsedSeconds = 0
        loading = false
        startTimer()
    }

    func goPrev() {
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        showAnswer = false
        resetTimer()
    }

    func goNext() {
        guard currentIndex < questionCount - 1 else { return }
        currentIndex += 1
        showAnswer = false
        resetTimer()
    }

    func toggleAnswer() { showAnswer.toggle() }

    private func startTimer() {
        stopTimer()
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                elapsedSeconds += 1
            }
        }
    }

    private func resetTimer() {
        elapsedSeconds = 0
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    deinit { timerTask?.cancel() }
}
