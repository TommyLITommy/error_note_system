package com.errornote.app.ui.viewmodel

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.errornote.app.data.PAGE_SIZE
import com.errornote.app.data.REVIEW_LIMIT
import com.errornote.app.data.model.*
import com.errornote.app.data.repository.ErrorNoteRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * 全局应用状态 ViewModel，对应 Web 端 AuthContext + QuestionFilterContext 的合并。
 * 管理：用户身份、科目/题型筛选、侧栏数据、全局 Toast 消息。
 */
class AppViewModel(application: Application) : AndroidViewModel(application) {

    private val repo = ErrorNoteRepository.getInstance(application)

    // ---------- 认证状态 ----------
    private val _user = MutableStateFlow<CurrentUser?>(null)
    val user: StateFlow<CurrentUser?> = _user.asStateFlow()

    private val _authLoading = MutableStateFlow(true)
    val authLoading: StateFlow<Boolean> = _authLoading.asStateFlow()

    /** 每次切换 Token 递增，触发列表刷新（对应 sessionKey） */
    private val _sessionKey = MutableStateFlow(0)
    val sessionKey: StateFlow<Int> = _sessionKey.asStateFlow()

    val isAdmin: Boolean get() = _user.value?.isAdmin == true

    // ---------- 筛选状态 ----------
    private val _selectedSubject = MutableStateFlow<Int?>(null)
    val selectedSubject: StateFlow<Int?> = _selectedSubject.asStateFlow()

    private val _selectedQuestionType = MutableStateFlow<Int?>(null)
    val selectedQuestionType: StateFlow<Int?> = _selectedQuestionType.asStateFlow()

    private val _subjects = MutableStateFlow<List<Subject>>(emptyList())
    val subjects: StateFlow<List<Subject>> = _subjects.asStateFlow()

    private val _subjectsLoading = MutableStateFlow(false)
    val subjectsLoading: StateFlow<Boolean> = _subjectsLoading.asStateFlow()

    private val _questionTypes = MutableStateFlow<List<QuestionType>>(emptyList())
    val questionTypes: StateFlow<List<QuestionType>> = _questionTypes.asStateFlow()

    private val _typesLoading = MutableStateFlow(false)
    val typesLoading: StateFlow<Boolean> = _typesLoading.asStateFlow()

    /** 题型计数版本号，数据变更后递增以刷新侧栏 Badge */
    private val _typeCountVersion = MutableStateFlow(0)
    val typeCountVersion: StateFlow<Int> = _typeCountVersion.asStateFlow()

    // ---------- 全局消息 ----------
    private val _toastMessage = MutableStateFlow<String?>(null)
    val toastMessage: StateFlow<String?> = _toastMessage.asStateFlow()

    init {
        viewModelScope.launch {
            repo.initToken()
            refreshUser()
            loadSubjects()
        }
    }

    fun showToast(msg: String) {
        _toastMessage.value = msg
    }

    fun clearToast() {
        _toastMessage.value = null
    }

    /** 刷新当前用户信息 */
    fun refreshUser() {
        viewModelScope.launch {
            _authLoading.value = true
            repo.getMe().onSuccess { _user.value = it }
                .onFailure { _user.value = null; showToast(it.message ?: "获取用户失败") }
            _authLoading.value = false
        }
    }

    /** 切换 Token / 用户身份 */
    fun switchToken(token: String) {
        viewModelScope.launch {
            _authLoading.value = true
            repo.switchToken(token)
            _sessionKey.update { it + 1 }
            refreshUser()
            // 切换用户后重新加载题型计数
            _selectedSubject.value?.let { loadQuestionTypes(it) }
        }
    }

    /** 加载科目列表，默认选中第一项 */
    fun loadSubjects() {
        viewModelScope.launch {
            _subjectsLoading.value = true
            repo.getSubjects().onSuccess { list ->
                _subjects.value = list
                if (list.isNotEmpty() && _selectedSubject.value == null) {
                    onSubjectChange(list.first().id)
                } else if (list.isEmpty()) {
                    showToast("暂无科目数据")
                }
            }.onFailure {
                _subjects.value = emptyList()
                showToast(it.message ?: "加载科目失败")
            }
            _subjectsLoading.value = false
        }
    }

    /** 切换科目，重置题型为「全部」 */
    fun onSubjectChange(subjectId: Int) {
        _selectedSubject.value = subjectId
        _selectedQuestionType.value = 0
        loadQuestionTypes(subjectId)
    }

    /** 切换题型筛选 */
    fun onQuestionTypeChange(typeId: Int) {
        _selectedQuestionType.value = typeId
    }

    /** 加载当前科目下的题型及计数 */
    fun loadQuestionTypes(subjectId: Int) {
        viewModelScope.launch {
            _typesLoading.value = true
            repo.getQuestionTypes(subjectId).onSuccess { _questionTypes.value = it }
                .onFailure { showToast(it.message ?: "加载题型失败") }
            _typesLoading.value = false
        }
    }

    fun createQuestionType(name: String, description: String? = null) {
        val subjectId = _selectedSubject.value ?: return
        viewModelScope.launch {
            repo.createQuestionType(subjectId, name, description)
                .onSuccess { qt ->
                    showToast("题型已创建")
                    loadQuestionTypes(subjectId)
                    _selectedQuestionType.value = qt.id
                }
                .onFailure { showToast(it.message ?: "创建失败") }
        }
    }

    fun renameQuestionType(typeId: Int, name: String) {
        val subjectId = _selectedSubject.value ?: return
        viewModelScope.launch {
            repo.updateQuestionType(typeId, subjectId, name)
                .onSuccess {
                    showToast("题型已更新")
                    loadQuestionTypes(subjectId)
                }
                .onFailure { showToast(it.message ?: "更新失败") }
        }
    }

    fun deleteQuestionType(typeId: Int) {
        val subjectId = _selectedSubject.value ?: return
        viewModelScope.launch {
            repo.deleteQuestionType(typeId, subjectId)
                .onSuccess {
                    showToast("题型已删除")
                    if (_selectedQuestionType.value == typeId) {
                        _selectedQuestionType.value = 0
                    }
                    loadQuestionTypes(subjectId)
                }
                .onFailure { showToast(it.message ?: "删除失败") }
        }
    }

    /** 数据变更后刷新侧栏题型计数 */
    fun refreshTypeCounts() {
        _typeCountVersion.update { it + 1 }
        _selectedSubject.value?.let { loadQuestionTypes(it) }
    }

    suspend fun getCurrentToken(): String = repo.getCurrentToken()
    fun repository(): ErrorNoteRepository = repo
}

/**
 * 错题库页面 ViewModel，对应 pages/WrongQuestionBank.tsx 的状态与逻辑。
 */
class WrongBankViewModel(application: Application) : AndroidViewModel(application) {

    private val repo = ErrorNoteRepository.getInstance(application)

    enum class Tab { PRIVATE, PUBLIC }

    private val _activeTab = MutableStateFlow(Tab.PRIVATE)
    val activeTab: StateFlow<Tab> = _activeTab.asStateFlow()

    private val _privateWrongs = MutableStateFlow<List<UserPrivateWrong>>(emptyList())
    val privateWrongs: StateFlow<List<UserPrivateWrong>> = _privateWrongs.asStateFlow()

    private val _publicWrongs = MutableStateFlow<List<PublicWrongBank>>(emptyList())
    val publicWrongs: StateFlow<List<PublicWrongBank>> = _publicWrongs.asStateFlow()

    private val _loading = MutableStateFlow(false)
    val loading: StateFlow<Boolean> = _loading.asStateFlow()

    private val _currentPage = MutableStateFlow(1)
    val currentPage: StateFlow<Int> = _currentPage.asStateFlow()

    private val _totalCount = MutableStateFlow(0)
    val totalCount: StateFlow<Int> = _totalCount.asStateFlow()

    private val _privateTabCount = MutableStateFlow(0)
    val privateTabCount: StateFlow<Int> = _privateTabCount.asStateFlow()

    private val _publicTabCount = MutableStateFlow(0)
    val publicTabCount: StateFlow<Int> = _publicTabCount.asStateFlow()

    private val _message = MutableStateFlow<String?>(null)
    val message: StateFlow<String?> = _message.asStateFlow()

    val pageSize = PAGE_SIZE

    fun setTab(tab: Tab) {
        _activeTab.value = tab
        _currentPage.value = 1
    }

    fun setPage(page: Int) {
        _currentPage.value = page
    }

    fun clearMessage() {
        _message.value = null
    }

    private val _showAddDialog = MutableStateFlow(false)
    val showAddDialog: StateFlow<Boolean> = _showAddDialog.asStateFlow()

    fun openAddDialog() {
        _showAddDialog.value = true
    }

    fun closeAddDialog() {
        _showAddDialog.value = false
    }

    /** 刷新当前列表与 Tab 计数 */
    fun refresh(isAdmin: Boolean, subjectId: Int?, questionTypeId: Int?) {
        val tab = if (isAdmin) Tab.PUBLIC else _activeTab.value
        loadList(isAdmin, subjectId, questionTypeId, tab, _currentPage.value)
        loadTabCounts(subjectId, questionTypeId, isAdmin)
    }

    /** 构建筛选参数 */
    private fun buildParams(page: Int, subjectId: Int?, questionTypeId: Int?) = Triple(
        subjectId,
        if (questionTypeId != null && questionTypeId > 0) questionTypeId else null,
        (page - 1) * PAGE_SIZE
    )

    /** 加载当前 Tab 的错题列表 */
    fun loadList(isAdmin: Boolean, subjectId: Int?, questionTypeId: Int?, tab: Tab, page: Int) {
        viewModelScope.launch {
            _loading.value = true
            val (sid, qtid, skip) = buildParams(page, subjectId, questionTypeId)
            val effectiveTab = if (isAdmin) Tab.PUBLIC else tab

            if (effectiveTab == Tab.PRIVATE) {
                repo.getPrivateWrongList(sid, qtid, skip, PAGE_SIZE).onSuccess { (list, total) ->
                    _privateWrongs.value = list
                    _totalCount.value = total
                    _privateTabCount.value = total
                }.onFailure { _message.value = it.message }
            } else {
                repo.getPublicWrongList(sid, qtid, skip, PAGE_SIZE).onSuccess { (list, total) ->
                    _publicWrongs.value = list
                    _totalCount.value = total
                    _publicTabCount.value = total
                }.onFailure { _message.value = it.message }
            }
            _loading.value = false
        }
    }

    /** 加载两个 Tab 的总数 Badge */
    fun loadTabCounts(subjectId: Int?, questionTypeId: Int?, isAdmin: Boolean) {
        viewModelScope.launch {
            val (sid, qtid, _) = buildParams(1, subjectId, questionTypeId)
            if (isAdmin) {
                repo.getPublicWrongList(sid, qtid, 0, 1).onSuccess { (_, total) ->
                    _publicTabCount.value = total
                }
            } else {
                repo.getPrivateWrongList(sid, qtid, 0, 1).onSuccess { (_, total) ->
                    _privateTabCount.value = total
                }
                repo.getPublicWrongList(sid, qtid, 0, 1).onSuccess { (_, total) ->
                    _publicTabCount.value = total
                }
            }
        }
    }

    fun contribute(questionId: Int, onSuccess: () -> Unit) {
        viewModelScope.launch {
            repo.contributeToPublic(questionId).onSuccess {
                _message.value = "已成功贡献到公共错题库"
                onSuccess()
            }.onFailure { _message.value = it.message }
        }
    }

    fun collect(questionId: Int, onSuccess: () -> Unit) {
        viewModelScope.launch {
            repo.collectToPrivate(questionId).onSuccess {
                _message.value = "已成功划归到个人错题库"
                onSuccess()
            }.onFailure { _message.value = it.message }
        }
    }

    fun deletePrivate(wrongId: Int, onSuccess: () -> Unit) {
        viewModelScope.launch {
            repo.deletePrivateWrong(wrongId).onSuccess {
                _message.value = "个人错题已删除"
                onSuccess()
            }.onFailure { _message.value = it.message }
        }
    }

    fun deletePublic(wrongId: Int, onSuccess: () -> Unit) {
        viewModelScope.launch {
            repo.deletePublicWrong(wrongId).onSuccess {
                _message.value = "已从公共错题库移除"
                onSuccess()
            }.onFailure { _message.value = it.message }
        }
    }
}

/**
 * 复习页面 ViewModel，对应 pages/ReviewSession.tsx。
 */
class ReviewViewModel(application: Application) : AndroidViewModel(application) {

    private val repo = ErrorNoteRepository.getInstance(application)

    enum class Source { PRIVATE, PUBLIC }

    private val _source = MutableStateFlow(Source.PRIVATE)
    val source: StateFlow<Source> = _source.asStateFlow()

    private val _questions = MutableStateFlow<List<Any>>(emptyList())
    val questions: StateFlow<List<Any>> = _questions.asStateFlow()

    private val _loading = MutableStateFlow(false)
    val loading: StateFlow<Boolean> = _loading.asStateFlow()

    private val _currentIndex = MutableStateFlow(0)
    val currentIndex: StateFlow<Int> = _currentIndex.asStateFlow()

    private val _showAnswer = MutableStateFlow(false)
    val showAnswer: StateFlow<Boolean> = _showAnswer.asStateFlow()

    /** 当前题目计时秒数，换题时归零 */
    private val _elapsedSeconds = MutableStateFlow(0)
    val elapsedSeconds: StateFlow<Int> = _elapsedSeconds.asStateFlow()

    fun setSource(source: Source) {
        _source.value = source
    }

    fun loadQuestions(isAdmin: Boolean, subjectId: Int?, questionTypeId: Int?) {
        if (subjectId == null) return
        viewModelScope.launch {
            _loading.value = true
            val qtid = if (questionTypeId != null && questionTypeId > 0) questionTypeId else null
            val effectiveSource = if (isAdmin) Source.PUBLIC else _source.value

            if (effectiveSource == Source.PRIVATE) {
                repo.getPrivateWrongList(subjectId, qtid, 0, REVIEW_LIMIT).onSuccess { (list, _) ->
                    _questions.value = list
                }.onFailure { _questions.value = emptyList() }
            } else {
                repo.getPublicWrongList(subjectId, qtid, 0, REVIEW_LIMIT).onSuccess { (list, _) ->
                    _questions.value = list
                }.onFailure { _questions.value = emptyList() }
            }
            _currentIndex.value = 0
            _showAnswer.value = false
            _elapsedSeconds.value = 0
            _loading.value = false
        }
    }

    fun goPrev() {
        if (_currentIndex.value > 0) {
            _currentIndex.value -= 1
            _showAnswer.value = false
            _elapsedSeconds.value = 0
        }
    }

    fun goNext() {
        if (_currentIndex.value < _questions.value.size - 1) {
            _currentIndex.value += 1
            _showAnswer.value = false
            _elapsedSeconds.value = 0
        }
    }

    fun toggleAnswer() {
        _showAnswer.value = !_showAnswer.value
    }

    /** 每秒递增计时，由 UI 层 LaunchedEffect 驱动 */
    fun tickTimer() {
        _elapsedSeconds.value += 1
    }
}
