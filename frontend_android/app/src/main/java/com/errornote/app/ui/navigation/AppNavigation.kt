package com.errornote.app.ui.navigation

import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.errornote.app.data.model.QuestionType
import com.errornote.app.ui.components.UserSwitcher
import com.errornote.app.ui.screens.ExportPdfDialog
import com.errornote.app.ui.screens.ReviewSessionScreen
import com.errornote.app.ui.screens.WrongQuestionBankScreen
import com.errornote.app.ui.viewmodel.AppViewModel
import com.errornote.app.ui.viewmodel.ReviewViewModel
import com.errornote.app.ui.viewmodel.WrongBankViewModel
import kotlinx.coroutines.launch

/** 导航路由，对应 Web 端 App.tsx 中的 Routes */
sealed class Screen(val route: String, val label: String) {
    data object Bank : Screen("bank", "错题库")
    data object Review : Screen("review", "错题复习")
}

/**
 * 主布局：侧栏（抽屉）+ 内容区。
 * 对应 Web 端 layouts/AppLayout.tsx + components/Sidebar.tsx。
 * 移动端用 NavigationDrawer 替代固定侧栏。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppNavigation() {
    val navController = rememberNavController()
    val appViewModel: AppViewModel = viewModel()
    val bankViewModel: WrongBankViewModel = viewModel()
    val reviewViewModel: ReviewViewModel = viewModel()

    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()

    val user by appViewModel.user.collectAsState()
    val authLoading by appViewModel.authLoading.collectAsState()
    val subjects by appViewModel.subjects.collectAsState()
    val subjectsLoading by appViewModel.subjectsLoading.collectAsState()
    val selectedSubject by appViewModel.selectedSubject.collectAsState()
    val selectedQuestionType by appViewModel.selectedQuestionType.collectAsState()
    val questionTypes by appViewModel.questionTypes.collectAsState()
    val typesLoading by appViewModel.typesLoading.collectAsState()
    val sessionKey by appViewModel.sessionKey.collectAsState()
    val toastMessage by appViewModel.toastMessage.collectAsState()

    val snackbarHostState = remember { SnackbarHostState() }
    LaunchedEffect(toastMessage) {
        toastMessage?.let {
            snackbarHostState.showSnackbar(it)
            appViewModel.clearToast()
        }
    }

    var currentToken by remember { mutableStateOf("") }
    LaunchedEffect(sessionKey) {
        currentToken = appViewModel.repository().getCurrentToken()
    }

    val navBackStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = navBackStackEntry?.destination?.route ?: Screen.Bank.route
    var showReviewExportModal by remember { mutableStateOf(false) }
    var showBankExportModal by remember { mutableStateOf(false) }
    var showCreateTypeDialog by remember { mutableStateOf(false) }
    var renameTarget by remember { mutableStateOf<QuestionType?>(null) }
    var deleteTarget by remember { mutableStateOf<QuestionType?>(null) }
    var typeNameInput by remember { mutableStateOf("") }

    val isAdminUser = user?.isAdmin == true

    val refreshBank: () -> Unit = {
        bankViewModel.refresh(isAdminUser, selectedSubject, selectedQuestionType)
        appViewModel.refreshTypeCounts()
    }

    ModalNavigationDrawer(
        drawerState = drawerState,
        drawerContent = {
            ModalDrawerSheet(Modifier.width(280.dp)) {
                // 用户切换
                UserSwitcher(
                    user = user,
                    loading = authLoading,
                    currentToken = currentToken,
                    onSwitchToken = { appViewModel.switchToken(it) }
                )

                // 应用标题
                Row(Modifier.padding(16.dp)) {
                    Icon(Icons.Default.MenuBook, contentDescription = null, tint = MaterialTheme.colorScheme.primary)
                    Spacer(Modifier.width(8.dp))
                    Text("错题管理系统", style = MaterialTheme.typography.titleMedium)
                }

                // 科目选择（数据来自后端 GET /api/questions/subjects）
                var subjectExpanded by remember { mutableStateOf(false) }
                val subjectLabel = when {
                    subjectsLoading -> "加载科目中..."
                    subjects.isEmpty() -> "暂无科目"
                    else -> subjects.find { it.id == selectedSubject }?.let { "${it.icon ?: ""} ${it.name}" } ?: "选择科目"
                }
                ExposedDropdownMenuBox(
                    expanded = subjectExpanded,
                    onExpandedChange = { if (!subjectsLoading) subjectExpanded = it },
                    modifier = Modifier.padding(horizontal = 16.dp).fillMaxWidth()
                ) {
                    OutlinedTextField(
                        value = subjectLabel,
                        onValueChange = {},
                        readOnly = true,
                        enabled = !subjectsLoading && subjects.isNotEmpty(),
                        modifier = Modifier.menuAnchor().fillMaxWidth(),
                        label = { Text("科目") },
                        trailingIcon = {
                            if (subjectsLoading) {
                                CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                            } else {
                                ExposedDropdownMenuDefaults.TrailingIcon(expanded = subjectExpanded)
                            }
                        }
                    )
                    ExposedDropdownMenu(expanded = subjectExpanded, onDismissRequest = { subjectExpanded = false }) {
                        if (subjects.isEmpty()) {
                            DropdownMenuItem(
                                text = { Text("无可用科目") },
                                onClick = { subjectExpanded = false },
                                enabled = false
                            )
                        } else {
                            subjects.forEach { s ->
                                DropdownMenuItem(
                                    text = { Text("${s.icon ?: ""} ${s.name}") },
                                    onClick = {
                                        appViewModel.onSubjectChange(s.id)
                                        subjectExpanded = false
                                    }
                                )
                            }
                        }
                    }
                }

                HorizontalDivider(Modifier.padding(vertical = 8.dp))

                // 主导航
                NavigationDrawerItem(
                    label = { Text("错题库") },
                    selected = currentRoute == Screen.Bank.route,
                    onClick = {
                        navController.navigate(Screen.Bank.route) { popUpTo(Screen.Bank.route) { inclusive = true } }
                        scope.launch { drawerState.close() }
                    },
                    icon = { Icon(Icons.Default.Storage, null) }
                )
                NavigationDrawerItem(
                    label = { Text("错题复习") },
                    selected = currentRoute == Screen.Review.route,
                    onClick = {
                        navController.navigate(Screen.Review.route)
                        scope.launch { drawerState.close() }
                    },
                    icon = { Icon(Icons.Default.AutoStories, null) }
                )

                HorizontalDivider(Modifier.padding(vertical = 8.dp))
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text("题型筛选", style = MaterialTheme.typography.labelSmall)
                    TextButton(
                        onClick = {
                            typeNameInput = ""
                            showCreateTypeDialog = true
                        },
                        contentPadding = PaddingValues(horizontal = 4.dp)
                    ) { Text("新增", style = MaterialTheme.typography.labelSmall) }
                }
                Text(
                    "基础只读 · 自定义仅本人",
                    Modifier.padding(horizontal = 16.dp),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )

                if (typesLoading) {
                    CircularProgressIndicator(Modifier.padding(16.dp).size(24.dp))
                } else {
                    // 「全部题型」选项
                    NavigationDrawerItem(
                        label = { Text("全部题型") },
                        selected = selectedQuestionType == null || selectedQuestionType == 0,
                        onClick = { appViewModel.onQuestionTypeChange(0) },
                        icon = { Icon(Icons.Default.List, null) }
                    )
                    questionTypes.forEach { qt ->
                        QuestionTypeDrawerItem(
                            questionType = qt,
                            selected = selectedQuestionType == qt.id,
                            onClick = { appViewModel.onQuestionTypeChange(qt.id) },
                            onRename = {
                                renameTarget = qt
                                typeNameInput = qt.name
                            },
                            onDelete = { deleteTarget = qt }
                        )
                    }
                }
            }
        }
    ) {
        Scaffold(
            snackbarHost = { SnackbarHost(snackbarHostState) },
            topBar = {
                TopAppBar(
                    title = {
                        Text(
                            when (currentRoute) {
                                Screen.Review.route -> "错题复习"
                                Screen.Bank.route -> if (user?.isAdmin == true) "公共错题库" else "错题库"
                                else -> "错题库"
                            },
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            style = MaterialTheme.typography.titleMedium
                        )
                    },
                    navigationIcon = {
                        IconButton(onClick = { scope.launch { drawerState.open() } }) {
                            Icon(Icons.Default.Menu, "打开菜单")
                        }
                    },
                    actions = {
                        when (currentRoute) {
                            Screen.Bank.route -> {
                                TextButton(
                                    onClick = { navController.navigate(Screen.Review.route) },
                                    contentPadding = PaddingValues(horizontal = 6.dp)
                                ) { Text("复习", style = MaterialTheme.typography.labelLarge) }
                                IconButton(onClick = refreshBank) {
                                    Icon(Icons.Default.Refresh, "刷新", modifier = Modifier.size(22.dp))
                                }
                                IconButton(onClick = { showBankExportModal = true }) {
                                    Icon(Icons.Default.PictureAsPdf, "导出 PDF", modifier = Modifier.size(22.dp))
                                }
                            }
                            Screen.Review.route -> {
                                TextButton(
                                    onClick = {
                                        reviewViewModel.loadQuestions(
                                            isAdminUser,
                                            selectedSubject,
                                            selectedQuestionType
                                        )
                                    },
                                    contentPadding = PaddingValues(horizontal = 6.dp)
                                ) { Text("刷新", style = MaterialTheme.typography.labelLarge) }
                                IconButton(onClick = { showReviewExportModal = true }) {
                                    Icon(Icons.Default.PictureAsPdf, "导出 PDF", modifier = Modifier.size(22.dp))
                                }
                            }
                        }
                    }
                )
            }
        ) { padding ->
            NavHost(
                navController = navController,
                startDestination = Screen.Bank.route,
                modifier = Modifier.padding(padding)
            ) {
                composable(Screen.Bank.route) {
                    WrongQuestionBankScreen(
                        appViewModel = appViewModel,
                        bankViewModel = bankViewModel
                    )
                }
                composable(Screen.Review.route) {
                    ReviewSessionScreen(
                        appViewModel = appViewModel,
                        reviewViewModel = reviewViewModel
                    )
                }
            }
        }

        if (showReviewExportModal && currentRoute == Screen.Review.route) {
            ExportPdfDialog(
                appViewModel = appViewModel,
                defaultSubjectId = selectedSubject,
                defaultQuestionTypeId = selectedQuestionType,
                onDismiss = { showReviewExportModal = false }
            )
        }
        if (showBankExportModal && currentRoute == Screen.Bank.route) {
            ExportPdfDialog(
                appViewModel = appViewModel,
                defaultSubjectId = selectedSubject,
                defaultQuestionTypeId = selectedQuestionType,
                onDismiss = { showBankExportModal = false }
            )
        }

        if (showCreateTypeDialog) {
            AlertDialog(
                onDismissRequest = { showCreateTypeDialog = false },
                title = { Text("新增自定义题型") },
                text = {
                    OutlinedTextField(
                        value = typeNameInput,
                        onValueChange = { typeNameInput = it },
                        label = { Text("名称") },
                        singleLine = true
                    )
                },
                confirmButton = {
                    TextButton(onClick = {
                        val name = typeNameInput.trim()
                        if (name.isNotEmpty()) {
                            appViewModel.createQuestionType(name)
                            showCreateTypeDialog = false
                        }
                    }) { Text("创建") }
                },
                dismissButton = {
                    TextButton(onClick = { showCreateTypeDialog = false }) { Text("取消") }
                }
            )
        }

        renameTarget?.let { target ->
            AlertDialog(
                onDismissRequest = { renameTarget = null },
                title = { Text("重命名题型") },
                text = {
                    OutlinedTextField(
                        value = typeNameInput,
                        onValueChange = { typeNameInput = it },
                        label = { Text("名称") },
                        singleLine = true
                    )
                },
                confirmButton = {
                    TextButton(onClick = {
                        val name = typeNameInput.trim()
                        if (name.isNotEmpty()) {
                            appViewModel.renameQuestionType(target.id, name)
                            renameTarget = null
                        }
                    }) { Text("保存") }
                },
                dismissButton = {
                    TextButton(onClick = { renameTarget = null }) { Text("取消") }
                }
            )
        }

        deleteTarget?.let { target ->
            AlertDialog(
                onDismissRequest = { deleteTarget = null },
                title = { Text("删除自定义题型") },
                text = { Text("若仍有题目引用将无法删除") },
                confirmButton = {
                    TextButton(onClick = {
                        appViewModel.deleteQuestionType(target.id)
                        deleteTarget = null
                    }) { Text("删除") }
                },
                dismissButton = {
                    TextButton(onClick = { deleteTarget = null }) { Text("取消") }
                }
            )
        }
    }
}

/** 题型菜单项，显示错题数量 Badge；自定义题型可改删 */
@Composable
private fun QuestionTypeDrawerItem(
    questionType: QuestionType,
    selected: Boolean,
    onClick: () -> Unit,
    onRename: () -> Unit,
    onDelete: () -> Unit,
) {
    NavigationDrawerItem(
        label = {
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column(Modifier.weight(1f)) {
                    Text(questionType.name, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    if (questionType.isCustom) {
                        Text(
                            "自定义",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.tertiary
                        )
                    }
                }
                Badge { Text("${questionType.question_count ?: 0}") }
                if (questionType.isCustom) {
                    IconButton(onClick = onRename, modifier = Modifier.size(28.dp)) {
                        Icon(Icons.Default.Edit, "重命名", modifier = Modifier.size(16.dp))
                    }
                    IconButton(onClick = onDelete, modifier = Modifier.size(28.dp)) {
                        Icon(Icons.Default.Delete, "删除", modifier = Modifier.size(16.dp))
                    }
                }
            }
        },
        selected = selected,
        onClick = onClick,
        icon = { Icon(Icons.Default.List, null) }
    )
}
