package com.errornote.app.ui.screens

import android.net.Uri
import android.widget.Toast
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.errornote.app.data.DifficultyConstants
import com.errornote.app.data.MIXED_QUESTION_TYPE
import com.errornote.app.data.PAGE_SIZE
import com.errornote.app.data.local.AddQuestionPrefStore
import com.errornote.app.data.model.*
import com.errornote.app.data.repository.ErrorNoteRepository
import com.errornote.app.ui.components.HtmlContent
import com.errornote.app.ui.components.WrongQuestionCard
import com.errornote.app.ui.components.rememberImagePickerState
import com.errornote.app.util.ImageHtml
import com.errornote.app.util.ImageTargetField
import com.errornote.app.ui.viewmodel.AppViewModel
import com.errornote.app.ui.viewmodel.WrongBankViewModel
import com.errornote.app.util.*
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * 错题库主页面，对应 Web 端 pages/WrongQuestionBank.tsx。
 * 功能：私有/公共 Tab、分页列表、贡献/划归/删除、导入、导出、详情。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WrongQuestionBankScreen(
    appViewModel: AppViewModel,
    bankViewModel: WrongBankViewModel
) {
    val user by appViewModel.user.collectAsState()
    val isAdmin = user?.isAdmin == true
    val selectedSubject by appViewModel.selectedSubject.collectAsState()
    val selectedQuestionType by appViewModel.selectedQuestionType.collectAsState()
    val sessionKey by appViewModel.sessionKey.collectAsState()

    val activeTab by bankViewModel.activeTab.collectAsState()
    val privateWrongs by bankViewModel.privateWrongs.collectAsState()
    val publicWrongs by bankViewModel.publicWrongs.collectAsState()
    val loading by bankViewModel.loading.collectAsState()
    val currentPage by bankViewModel.currentPage.collectAsState()
    val totalCount by bankViewModel.totalCount.collectAsState()
    val privateTabCount by bankViewModel.privateTabCount.collectAsState()
    val publicTabCount by bankViewModel.publicTabCount.collectAsState()
    val message by bankViewModel.message.collectAsState()

    val showAddModal by bankViewModel.showAddDialog.collectAsState()
    var detailItem by remember { mutableStateOf<Any?>(null) }
    var detailIndex by remember { mutableIntStateOf(0) }

    val effectiveTab = if (isAdmin) WrongBankViewModel.Tab.PUBLIC else activeTab

    // 筛选或会话变化时重新加载
    LaunchedEffect(selectedSubject, selectedQuestionType, effectiveTab, currentPage, sessionKey, isAdmin) {
        bankViewModel.loadList(isAdmin, selectedSubject, selectedQuestionType, effectiveTab, currentPage)
    }
    LaunchedEffect(selectedSubject, selectedQuestionType, sessionKey, appViewModel.typeCountVersion.collectAsState().value) {
        bankViewModel.loadTabCounts(selectedSubject, selectedQuestionType, isAdmin)
    }

    // Snackbar 提示
    val snackbarHostState = remember { SnackbarHostState() }
    LaunchedEffect(message) {
        message?.let {
            snackbarHostState.showSnackbar(it)
            bankViewModel.clearMessage()
        }
    }

    val reload: () -> Unit = {
        bankViewModel.refresh(isAdmin, selectedSubject, selectedQuestionType)
        appViewModel.refreshTypeCounts()
    }

    Scaffold(
        snackbarHost = { SnackbarHost(snackbarHostState) },
        floatingActionButton = {
            if (!isAdmin) {
                ExtendedFloatingActionButton(
                    onClick = { bankViewModel.openAddDialog() },
                    icon = { Icon(Icons.Default.Add, "添加错题") },
                    text = { Text("添加错题", style = MaterialTheme.typography.labelLarge) }
                )
            }
        }
    ) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            if (!isAdmin) {
                TabRow(
                    selectedTabIndex = if (activeTab == WrongBankViewModel.Tab.PRIVATE) 0 else 1,
                    modifier = Modifier.height(36.dp)
                ) {
                    Tab(
                        selected = activeTab == WrongBankViewModel.Tab.PRIVATE,
                        onClick = { bankViewModel.setTab(WrongBankViewModel.Tab.PRIVATE) },
                        modifier = Modifier.height(36.dp),
                        text = { Text("私有 ($privateTabCount)", style = MaterialTheme.typography.labelSmall) }
                    )
                    Tab(
                        selected = activeTab == WrongBankViewModel.Tab.PUBLIC,
                        onClick = { bankViewModel.setTab(WrongBankViewModel.Tab.PUBLIC) },
                        modifier = Modifier.height(36.dp),
                        text = { Text("公共 ($publicTabCount)", style = MaterialTheme.typography.labelSmall) }
                    )
                }
            }

            val alertText = when {
                isAdmin -> "管理员仅管理公共库；添加个人错题请切换为 guest1"
                effectiveTab == WrongBankViewModel.Tab.PRIVATE -> "私有库仅本人可见；可贡献到公共库。点 + 导入错题"
                else -> "公共库访客不可删；可用「划归」加入个人库"
            }
            Text(
                alertText,
                Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp, vertical = 4.dp),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )

            if (loading) {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            } else {
                val isEmpty = if (effectiveTab == WrongBankViewModel.Tab.PRIVATE) privateWrongs.isEmpty() else publicWrongs.isEmpty()
                if (isEmpty) {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Text(
                            if (effectiveTab == WrongBankViewModel.Tab.PRIVATE) "暂无个人错题，快去导入或从公共库划归吧"
                            else "暂无公共错题，快去贡献吧"
                        )
                    }
                } else {
                    LazyColumn(Modifier.weight(1f).padding(horizontal = 8.dp)) {
                        if (effectiveTab == WrongBankViewModel.Tab.PRIVATE) {
                            itemsIndexed(privateWrongs) { index, item ->
                                WrongQuestionCard(
                                    displayIndex = (currentPage - 1) * PAGE_SIZE + index + 1,
                                    title = item.title,
                                    difficulty = item.difficulty,
                                    subjectName = item.subject_name,
                                    typeName = item.question_type_name,
                                    isPrivate = true,
                                    collectCount = null,
                                    source = item.source,
                                    personalNote = item.personal_note,
                                    showDelete = item.user_id == user?.id,
                                    showContribute = true,
                                    showCollect = false,
                                    onViewDetail = { detailItem = item; detailIndex = (currentPage - 1) * PAGE_SIZE + index + 1 },
                                    onContribute = { bankViewModel.contribute(item.question_id, reload) },
                                    onDelete = { bankViewModel.deletePrivate(item.id, reload) }
                                )
                            }
                        } else {
                            itemsIndexed(publicWrongs) { index, item ->
                                WrongQuestionCard(
                                    displayIndex = (currentPage - 1) * PAGE_SIZE + index + 1,
                                    title = item.title,
                                    difficulty = item.difficulty,
                                    subjectName = item.subject_name,
                                    typeName = item.question_type_name,
                                    isPrivate = false,
                                    collectCount = item.total_collect_count,
                                    source = null,
                                    personalNote = null,
                                    showDelete = isAdmin,
                                    showContribute = false,
                                    showCollect = !isAdmin,
                                    onViewDetail = { detailItem = item; detailIndex = (currentPage - 1) * PAGE_SIZE + index + 1 },
                                    onCollect = { bankViewModel.collect(item.question_id, reload) },
                                    onDelete = { bankViewModel.deletePublic(item.id, reload) }
                                )
                            }
                        }
                    }

                    // 分页
                    Row(
                        Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp),
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        TextButton(
                            onClick = { if (currentPage > 1) bankViewModel.setPage(currentPage - 1) },
                            enabled = currentPage > 1
                        ) { Text("上一页") }
                        Text("第 $currentPage 页 / 共 $totalCount 条", Modifier.padding(horizontal = 16.dp))
                        TextButton(
                            onClick = { if (currentPage * PAGE_SIZE < totalCount) bankViewModel.setPage(currentPage + 1) },
                            enabled = currentPage * PAGE_SIZE < totalCount
                        ) { Text("下一页") }
                    }
                }
            }
        }
    }

    if (showAddModal) {
        AddQuestionDialog(
            appViewModel = appViewModel,
            onDismiss = { bankViewModel.closeAddDialog() },
            onSuccess = {
                bankViewModel.setPage(1)
                reload()
            }
        )
    }

    if (detailItem != null) {
        QuestionDetailDialog(
            item = detailItem,
            displayIndex = detailIndex,
            onDismiss = { detailItem = null }
        )
    }
}

/** 题目详情弹窗，对应 QuestionDetailModal.tsx */
@Composable
fun QuestionDetailDialog(item: Any?, displayIndex: Int, onDismiss: () -> Unit) {
    if (item == null) return

    val (title, answer, analysis, difficulty, subjectName, typeName, questionId, personalNote) = when (item) {
        is UserPrivateWrong -> DetailFields(item.title, item.answer, item.analysis, item.difficulty, item.subject_name, item.question_type_name, item.question_id, item.personal_note)
        is PublicWrongBank -> DetailFields(item.title, item.answer, item.analysis, item.difficulty, item.subject_name, item.question_type_name, item.question_id, null)
        else -> return
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("题目详情") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    AssistChip(onClick = {}, label = { Text("第 $displayIndex 题") })
                    AssistChip(onClick = {}, label = { Text("ID $questionId") })
                    AssistChip(onClick = {}, label = { Text(com.errornote.app.data.DifficultyConstants.LABELS.getOrElse(difficulty) { "未知" }) })
                    subjectName?.let { AssistChip(onClick = {}, label = { Text(it) }) }
                }
                Spacer(Modifier.height(12.dp))
                Text("题目", style = MaterialTheme.typography.labelMedium)
                HtmlContent(title)
                answer?.let {
                    Spacer(Modifier.height(8.dp))
                    Text("答案", style = MaterialTheme.typography.labelMedium)
                    HtmlContent(it)
                }
                analysis?.let {
                    Spacer(Modifier.height(8.dp))
                    Text("解析", style = MaterialTheme.typography.labelMedium)
                    HtmlContent(it)
                }
                personalNote?.let {
                    Spacer(Modifier.height(8.dp))
                    Surface(color = androidx.compose.ui.graphics.Color(0xFFFFFBEB)) {
                        Column(Modifier.padding(8.dp)) {
                            Text("个人笔记", style = MaterialTheme.typography.labelSmall)
                            Text(it)
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("关闭") } }
    )
}

private data class DetailFields(
    val title: String, val answer: String?, val analysis: String?, val difficulty: Int,
    val subjectName: String?, val typeName: String?, val questionId: Int, val personalNote: String?
)

/** 导入错题弹窗，对应 AddQuestionModal.tsx（单题 + 批量文本/JSON） */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddQuestionDialog(
    appViewModel: AppViewModel,
    onDismiss: () -> Unit,
    onSuccess: () -> Unit
) {
    val context = LocalContext.current
    val repo = remember { ErrorNoteRepository.getInstance(context) }
    val scope = rememberCoroutineScope()
    val subjects by appViewModel.subjects.collectAsState()
    val defaultSubject by appViewModel.selectedSubject.collectAsState()
    val defaultQuestionType by appViewModel.selectedQuestionType.collectAsState()

    var tabIndex by remember { mutableIntStateOf(0) }
    var subjectId by remember { mutableStateOf<Int?>(null) }
    var typeId by remember { mutableStateOf<Int?>(null) }
    var difficulty by remember { mutableIntStateOf(3) }
    var questionTypes by remember { mutableStateOf<List<QuestionType>>(emptyList()) }
    var title by remember { mutableStateOf("") }
    var answer by remember { mutableStateOf("") }
    var analysis by remember { mutableStateOf("") }
    var personalNote by remember { mutableStateOf("") }
    var batchText by remember { mutableStateOf("") }
    var batchJson by remember { mutableStateOf("") }
    var loading by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var imageTarget by remember { mutableStateOf(ImageTargetField.TITLE) }
    var adjustUri by remember { mutableStateOf<Uri?>(null) }
    var pendingTypeId by remember { mutableStateOf<Int?>(null) }
    var prefsInitialized by remember { mutableStateOf(false) }

    val imagePicker = rememberImagePickerState { uri -> adjustUri = uri }

    fun clearQuestionFields() {
        title = ""
        answer = ""
        analysis = ""
        personalNote = ""
        batchText = ""
        batchJson = ""
    }

    fun saveQuestion() {
        if (subjectId == null || typeId == null) {
            errorMsg = "请选择科目和题型"
            return
        }
        scope.launch {
            loading = true
            errorMsg = null
            try {
                when (tabIndex) {
                    0, 2 -> {
                        if (!hasContent(title)) {
                            errorMsg = "请填写题目或添加题目图片"
                            return@launch
                        }
                        withContext(kotlinx.coroutines.Dispatchers.IO) {
                            repo.addPrivateWrong(
                                AddPrivateWrongBody(
                                    subjectId!!, typeId!!, title,
                                    answer.ifBlank { null },
                                    analysis.ifBlank { null },
                                    difficulty,
                                    personalNote.ifBlank { null }
                                )
                            )
                        }.onSuccess {
                            withContext(kotlinx.coroutines.Dispatchers.IO) {
                                AddQuestionPrefStore.save(context, subjectId!!, typeId!!, difficulty)
                            }
                            clearQuestionFields()
                            Toast.makeText(context, "保存成功，可继续添加下一题", Toast.LENGTH_SHORT).show()
                            onSuccess()
                        }.onFailure { errorMsg = it.message }
                    }
                    else -> {
                        val items = when {
                            batchJson.isNotBlank() -> try {
                                parseBatchJson(batchJson)
                            } catch (e: Exception) {
                                errorMsg = e.message
                                emptyList()
                            }
                            batchText.isNotBlank() -> parseBatchText(batchText)
                            else -> emptyList()
                        }
                        if (items.isEmpty()) {
                            errorMsg = errorMsg ?: "没有可导入的有效题目"
                            return@launch
                        }
                        withContext(kotlinx.coroutines.Dispatchers.IO) {
                            repo.batchAddPrivateWrong(
                                BatchAddPrivateWrongBody(subjectId!!, typeId!!, difficulty, items)
                            )
                        }.onSuccess {
                            withContext(kotlinx.coroutines.Dispatchers.IO) {
                                AddQuestionPrefStore.save(context, subjectId!!, typeId!!, difficulty)
                            }
                            clearQuestionFields()
                            Toast.makeText(context, "批量导入成功，可继续添加", Toast.LENGTH_SHORT).show()
                            onSuccess()
                        }.onFailure { errorMsg = it.message }
                    }
                }
            } finally {
                loading = false
            }
        }
    }

    fun appendImageHtml(field: ImageTargetField, html: String) {
        when (field) {
            ImageTargetField.TITLE -> title = ImageHtml.appendImageHtml(title, html)
            ImageTargetField.ANSWER -> answer = ImageHtml.appendImageHtml(answer, html)
            ImageTargetField.ANALYSIS -> analysis = ImageHtml.appendImageHtml(analysis, html)
        }
    }

    if (adjustUri != null) {
        ImageAdjustScreen(
            sourceUri = adjustUri!!,
            onDismiss = { adjustUri = null },
            onConfirm = { html ->
                appendImageHtml(imageTarget, html)
                adjustUri = null
            }
        )
    }

    LaunchedEffect(subjects, defaultSubject, defaultQuestionType) {
        if (prefsInitialized || subjects.isEmpty()) return@LaunchedEffect
        val saved = withContext(kotlinx.coroutines.Dispatchers.IO) {
            AddQuestionPrefStore.load(context)
        }
        subjectId = saved.subjectId ?: defaultSubject ?: subjects.firstOrNull()?.id
        difficulty = saved.difficulty
        pendingTypeId = saved.questionTypeId
            ?: defaultQuestionType?.takeIf { it > 0 }
        prefsInitialized = true
    }

    LaunchedEffect(subjectId) {
        subjectId?.let { sid ->
            repo.getQuestionTypes(sid).onSuccess { types ->
                questionTypes = types
                if (typeId == null && pendingTypeId != null) {
                    typeId = types.find { it.id == pendingTypeId }?.id
                    pendingTypeId = null
                }
            }
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.96f)
                .fillMaxHeight(0.92f),
            shape = MaterialTheme.shapes.large
        ) {
            Column(Modifier.fillMaxSize()) {
                Text(
                    "导入错题",
                    style = MaterialTheme.typography.titleLarge,
                    modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 8.dp)
                )

                Column(
                    Modifier
                        .weight(1f)
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = 16.dp)
                ) {
                // 共用筛选：科目、题型、难度
                Text("科目", style = MaterialTheme.typography.labelMedium)
                var subjectExpanded by remember { mutableStateOf(false) }
                ExposedDropdownMenuBox(expanded = subjectExpanded, onExpandedChange = { subjectExpanded = it }) {
                    OutlinedTextField(
                        value = subjects.find { it.id == subjectId }?.name ?: "选择科目",
                        onValueChange = {}, readOnly = true,
                        modifier = Modifier.menuAnchor().fillMaxWidth()
                    )
                    ExposedDropdownMenu(expanded = subjectExpanded, onDismissRequest = { subjectExpanded = false }) {
                        subjects.forEach { s ->
                            DropdownMenuItem(text = { Text("${s.icon ?: ""} ${s.name}") }, onClick = {
                                subjectId = s.id
                                typeId = null
                                pendingTypeId = null
                                subjectExpanded = false
                            })
                        }
                    }
                }

                Spacer(Modifier.height(8.dp))

                // 题型选择
                Text("题型", style = MaterialTheme.typography.labelMedium)
                var typeExpanded by remember { mutableStateOf(false) }
                ExposedDropdownMenuBox(expanded = typeExpanded, onExpandedChange = { typeExpanded = it }) {
                    OutlinedTextField(
                        value = questionTypes.find { it.id == typeId }?.name ?: "选择题型",
                        onValueChange = {}, readOnly = true,
                        modifier = Modifier.menuAnchor().fillMaxWidth()
                    )
                    ExposedDropdownMenu(expanded = typeExpanded, onDismissRequest = { typeExpanded = false }) {
                        questionTypes.forEach { qt ->
                            DropdownMenuItem(text = { Text(qt.name) }, onClick = {
                                typeId = qt.id; typeExpanded = false
                            })
                        }
                    }
                }

                Spacer(Modifier.height(8.dp))
                Text("难度", style = MaterialTheme.typography.labelMedium)
                var difficultyExpanded by remember { mutableStateOf(false) }
                ExposedDropdownMenuBox(
                    expanded = difficultyExpanded,
                    onExpandedChange = { difficultyExpanded = it },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    OutlinedTextField(
                        value = DifficultyConstants.OPTIONS.find { it.first == difficulty }?.second ?: "3 - 中等",
                        onValueChange = {},
                        readOnly = true,
                        modifier = Modifier.menuAnchor().fillMaxWidth()
                    )
                    ExposedDropdownMenu(expanded = difficultyExpanded, onDismissRequest = { difficultyExpanded = false }) {
                        DifficultyConstants.OPTIONS.forEach { (value, label) ->
                            DropdownMenuItem(
                                text = { Text(label) },
                                onClick = {
                                    difficulty = value
                                    difficultyExpanded = false
                                }
                            )
                        }
                    }
                }

                Spacer(Modifier.height(8.dp))
                TabRow(selectedTabIndex = tabIndex, modifier = Modifier.height(40.dp)) {
                    Tab(selected = tabIndex == 0, onClick = { tabIndex = 0 }, modifier = Modifier.height(40.dp), text = { Text("单题", style = MaterialTheme.typography.labelMedium) })
                    Tab(selected = tabIndex == 1, onClick = { tabIndex = 1 }, modifier = Modifier.height(40.dp), text = { Text("批量", style = MaterialTheme.typography.labelMedium) })
                    Tab(selected = tabIndex == 2, onClick = { tabIndex = 2 }, modifier = Modifier.height(40.dp), text = { Text("图片", style = MaterialTheme.typography.labelMedium) })
                }

                when (tabIndex) {
                    0 -> {
                        QuestionRichField(
                            label = "题目 *",
                            value = title,
                            onValueChange = { title = it },
                            onGallery = { imageTarget = ImageTargetField.TITLE; imagePicker.pickGallery() },
                            onCamera = { imageTarget = ImageTargetField.TITLE; imagePicker.takePhoto() }
                        )
                        QuestionRichField(
                            label = "答案",
                            value = answer,
                            onValueChange = { answer = it },
                            onGallery = { imageTarget = ImageTargetField.ANSWER; imagePicker.pickGallery() },
                            onCamera = { imageTarget = ImageTargetField.ANSWER; imagePicker.takePhoto() }
                        )
                        QuestionRichField(
                            label = "解析",
                            value = analysis,
                            onValueChange = { analysis = it },
                            onGallery = { imageTarget = ImageTargetField.ANALYSIS; imagePicker.pickGallery() },
                            onCamera = { imageTarget = ImageTargetField.ANALYSIS; imagePicker.takePhoto() }
                        )
                        OutlinedTextField(value = personalNote, onValueChange = { personalNote = it }, label = { Text("个人笔记") }, modifier = Modifier.fillMaxWidth())
                    }
                    1 -> {
                        Text("文本模式（用 --- 分隔多题）", style = MaterialTheme.typography.labelSmall)
                        OutlinedTextField(value = batchText, onValueChange = { batchText = it }, modifier = Modifier.fillMaxWidth().height(120.dp))
                        Text("或 JSON 数组", style = MaterialTheme.typography.labelSmall)
                        OutlinedTextField(value = batchJson, onValueChange = { batchJson = it }, modifier = Modifier.fillMaxWidth().height(80.dp))
                    }
                    else -> {
                        Text("选择要插入的字段，然后从相册选图或拍照；拍照后可裁剪、旋转", style = MaterialTheme.typography.bodySmall)
                        Spacer(Modifier.height(8.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            FilterChip(
                                selected = imageTarget == ImageTargetField.TITLE,
                                onClick = { imageTarget = ImageTargetField.TITLE },
                                label = { Text("题目") }
                            )
                            FilterChip(
                                selected = imageTarget == ImageTargetField.ANSWER,
                                onClick = { imageTarget = ImageTargetField.ANSWER },
                                label = { Text("答案") }
                            )
                            FilterChip(
                                selected = imageTarget == ImageTargetField.ANALYSIS,
                                onClick = { imageTarget = ImageTargetField.ANALYSIS },
                                label = { Text("解析") }
                            )
                        }
                        Spacer(Modifier.height(8.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedButton(onClick = { imagePicker.pickGallery() }) {
                                Icon(Icons.Default.PhotoLibrary, null, Modifier.size(18.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("从相册选择")
                            }
                            OutlinedButton(onClick = { imagePicker.takePhoto() }) {
                                Icon(Icons.Default.PhotoCamera, null, Modifier.size(18.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("拍照")
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        if (hasContent(title)) {
                            Text("题目", style = MaterialTheme.typography.labelSmall)
                            ImageAttachmentPreview(title)
                        }
                        if (hasContent(answer)) {
                            Text("答案", style = MaterialTheme.typography.labelSmall)
                            ImageAttachmentPreview(answer)
                        }
                        if (hasContent(analysis)) {
                            Text("解析", style = MaterialTheme.typography.labelSmall)
                            ImageAttachmentPreview(analysis)
                        }
                    }
                }
                errorMsg?.let {
                    Spacer(Modifier.height(8.dp))
                    Text(it, color = MaterialTheme.colorScheme.error)
                }
                Spacer(Modifier.height(16.dp))
                }

                HorizontalDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.End,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    TextButton(onClick = onDismiss) { Text("取消") }
                    Spacer(Modifier.width(8.dp))
                    Button(
                        enabled = !loading,
                        onClick = { saveQuestion() }
                    ) { Text(if (loading) "提交中…" else "保存") }
                }
            }
        }
    }
}

@Composable
private fun QuestionRichField(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    onGallery: () -> Unit,
    onCamera: () -> Unit
) {
    val imageBlocks = remember(value) { extractImageHtmlBlocks(value) }
    val plainText = remember(value) { extractEditablePlainText(value) }

    OutlinedTextField(
        value = plainText,
        onValueChange = { onValueChange(mergePlainTextAndImages(it, extractImageHtmlBlocks(value))) },
        label = { Text(label) },
        placeholder = {
            if (imageBlocks.isNotEmpty()) Text("可继续输入文字（图片见下方预览）")
        },
        modifier = Modifier.fillMaxWidth()
    )
    ImageFieldActions(label.removeSuffix(" *"), onGallery = onGallery, onCamera = onCamera)
    if (imageBlocks.isNotEmpty()) {
        ImageAttachmentPreview(value)
    }
}

@Composable
private fun ImageAttachmentPreview(html: String) {
    val count = ImageHtml.countImages(html)
    if (count <= 0) return
    Column(Modifier.padding(vertical = 4.dp)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Icon(Icons.Default.Image, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
            Text("已添加 $count 张图片", style = MaterialTheme.typography.bodySmall)
        }
        HtmlContent(html, modifier = Modifier.heightIn(max = 140.dp), minHeight = 60)
    }
}

@Composable
private fun ImageFieldActions(label: String, onGallery: () -> Unit, onCamera: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(bottom = 4.dp),
        horizontalArrangement = Arrangement.End,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text("$label 图片", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.width(8.dp))
        TextButton(onClick = onGallery, contentPadding = PaddingValues(horizontal = 6.dp, vertical = 0.dp)) {
            Icon(Icons.Default.PhotoLibrary, null, Modifier.size(16.dp))
            Spacer(Modifier.width(2.dp))
            Text("相册", style = MaterialTheme.typography.labelSmall)
        }
        TextButton(onClick = onCamera, contentPadding = PaddingValues(horizontal = 6.dp, vertical = 0.dp)) {
            Icon(Icons.Default.PhotoCamera, null, Modifier.size(16.dp))
            Spacer(Modifier.width(2.dp))
            Text("拍照", style = MaterialTheme.typography.labelSmall)
        }
    }
}

/** PDF 导出弹窗，对应 ExportPdfModal.tsx */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ExportPdfDialog(
    appViewModel: AppViewModel,
    defaultSubjectId: Int?,
    defaultQuestionTypeId: Int?,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val repo = remember { ErrorNoteRepository.getInstance(context) }
    val scope = rememberCoroutineScope()
    val isAdmin = appViewModel.isAdmin
    val subjects by appViewModel.subjects.collectAsState()

    var subjectId by remember { mutableStateOf(defaultSubjectId) }
    var source by remember { mutableStateOf(if (isAdmin) "public" else "private") }
    var questionTypeId by remember { mutableIntStateOf(defaultQuestionTypeId ?: MIXED_QUESTION_TYPE) }
    var count by remember { mutableIntStateOf(10) }
    var shuffle by remember { mutableStateOf(false) }
    var loading by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("导出错题 PDF") },
        text = {
            Column {
                Text("PDF 结构：前半部分为题目（无答案），后半部分统一附答案与解析。单次最多 50 题。", style = MaterialTheme.typography.bodySmall)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = count.toString(), onValueChange = { count = it.toIntOrNull() ?: 10 }, label = { Text("导出数量 (1-50)") })
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(checked = shuffle, onCheckedChange = { shuffle = it })
                    Text("随机抽题")
                }
                message?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        },
        confirmButton = {
            TextButton(enabled = !loading && subjectId != null, onClick = {
                scope.launch {
                    loading = true
                    val params = ExportPdfParams(
                        subject_id = subjectId!!,
                        source = source,
                        question_type_id = if (questionTypeId > 0) questionTypeId else null,
                        count = count.coerceIn(1, 50),
                        shuffle = shuffle
                    )
                    repo.exportPdf(params, context.cacheDir, isAdmin).onSuccess { file ->
                        // 通过 Intent 分享 PDF
                        val uri = androidx.core.content.FileProvider.getUriForFile(
                            context, "${context.packageName}.fileprovider", file
                        )
                        val intent = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
                            type = "application/pdf"
                            putExtra(android.content.Intent.EXTRA_STREAM, uri)
                            addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        context.startActivity(android.content.Intent.createChooser(intent, "分享 PDF"))
                        onDismiss()
                    }.onFailure { message = it.message }
                    loading = false
                }
            }) { Text(if (loading) "导出中…" else "导出并分享") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("取消") } }
    )
}
