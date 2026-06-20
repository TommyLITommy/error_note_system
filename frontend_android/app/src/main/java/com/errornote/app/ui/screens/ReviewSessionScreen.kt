package com.errornote.app.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.errornote.app.data.DifficultyConstants
import com.errornote.app.data.model.PublicWrongBank
import com.errornote.app.data.model.UserPrivateWrong
import com.errornote.app.ui.components.HtmlContent
import com.errornote.app.ui.viewmodel.AppViewModel
import com.errornote.app.ui.viewmodel.ReviewViewModel
import com.errornote.app.util.formatElapsed
import com.errornote.app.util.hasContent
import kotlinx.coroutines.delay

/**
 * 错题复习页面，对应 Web 端 pages/ReviewSession.tsx。
 * 顶栏「刷新 / PDF」由 AppNavigation 统一提供，此处仅保留题目区。
 */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun ReviewSessionScreen(
    appViewModel: AppViewModel,
    reviewViewModel: ReviewViewModel
) {
    val user by appViewModel.user.collectAsState()
    val isAdmin = user?.isAdmin == true
    val selectedSubject by appViewModel.selectedSubject.collectAsState()
    val selectedQuestionType by appViewModel.selectedQuestionType.collectAsState()
    val sessionKey by appViewModel.sessionKey.collectAsState()

    val source by reviewViewModel.source.collectAsState()
    val questions by reviewViewModel.questions.collectAsState()
    val loading by reviewViewModel.loading.collectAsState()
    val currentIndex by reviewViewModel.currentIndex.collectAsState()
    val showAnswer by reviewViewModel.showAnswer.collectAsState()
    val elapsedSeconds by reviewViewModel.elapsedSeconds.collectAsState()

    val effectiveSource = if (isAdmin) ReviewViewModel.Source.PUBLIC else source

    LaunchedEffect(selectedSubject, selectedQuestionType, effectiveSource, sessionKey, isAdmin) {
        reviewViewModel.loadQuestions(isAdmin, selectedSubject, selectedQuestionType)
    }

    LaunchedEffect(currentIndex, questions.size) {
        while (true) {
            delay(1000)
            if (questions.isNotEmpty()) reviewViewModel.tickTimer()
        }
    }

    if (selectedSubject == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Text("请先在侧栏选择科目")
        }
        return
    }

    Column(
        Modifier
            .fillMaxSize()
            .padding(horizontal = 8.dp, vertical = 4.dp)
    ) {
        // 来源切换（紧凑）
        if (!isAdmin) {
            Row(
                Modifier.padding(bottom = 4.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                FilterChip(
                    selected = source == ReviewViewModel.Source.PRIVATE,
                    onClick = { reviewViewModel.setSource(ReviewViewModel.Source.PRIVATE) },
                    label = { Text("个人", style = MaterialTheme.typography.labelSmall) },
                    modifier = Modifier.height(28.dp)
                )
                FilterChip(
                    selected = source == ReviewViewModel.Source.PUBLIC,
                    onClick = { reviewViewModel.setSource(ReviewViewModel.Source.PUBLIC) },
                    label = { Text("公共", style = MaterialTheme.typography.labelSmall) },
                    modifier = Modifier.height(28.dp)
                )
            }
        }

        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator()
            }
        } else if (questions.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(
                    "当前筛选下暂无错题",
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.Gray
                )
            }
        } else {
            val current = questions.getOrNull(currentIndex)
            val progress = if (questions.isNotEmpty()) (currentIndex + 1).toFloat() / questions.size else 0f

            FlowRow(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(4.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                ReviewTagChip("${currentIndex + 1}/${questions.size}")
                when (val q = current) {
                    is UserPrivateWrong -> {
                        q.subject_name?.let { ReviewTagChip(it) }
                        q.question_type_name?.let { ReviewTagChip(it) }
                        ReviewTagChip(DifficultyConstants.LABELS.getOrElse(q.difficulty) { "未知" })
                    }
                    is PublicWrongBank -> {
                        q.subject_name?.let { ReviewTagChip(it) }
                        q.question_type_name?.let { ReviewTagChip(it) }
                        ReviewTagChip(DifficultyConstants.LABELS.getOrElse(q.difficulty) { "未知" })
                    }
                }
                Row(
                    modifier = Modifier.align(Alignment.CenterVertically),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        Icons.Default.Timer,
                        null,
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.size(16.dp)
                    )
                    Text(
                        formatElapsed(elapsedSeconds),
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.primary,
                        maxLines = 1,
                        softWrap = false
                    )
                    FilledTonalButton(
                        onClick = { reviewViewModel.toggleAnswer() },
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 2.dp),
                        modifier = Modifier.height(28.dp)
                    ) {
                        Icon(
                            if (showAnswer) Icons.Default.VisibilityOff else Icons.Default.Visibility,
                            null,
                            modifier = Modifier.size(14.dp)
                        )
                        Spacer(Modifier.width(4.dp))
                        Text(
                            if (showAnswer) "隐藏" else "答案",
                            style = MaterialTheme.typography.labelSmall
                        )
                    }
                }
            }

            LinearProgressIndicator(
                progress = { progress },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp, bottom = 6.dp)
                    .height(3.dp)
            )

            Column(
                Modifier.weight(1f).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Surface(
                    shape = MaterialTheme.shapes.medium,
                    color = Color(0xFFF8FAFC),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Column(Modifier.padding(horizontal = 10.dp, vertical = 8.dp)) {
                        Text("题目", style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                        when (val q = current) {
                            is UserPrivateWrong -> {
                                HtmlContent(q.title, minHeight = 36)
                                q.personal_note?.let { note ->
                                    Spacer(Modifier.height(6.dp))
                                    Surface(color = Color(0xFFFFFBEB)) {
                                        Column(Modifier.padding(6.dp)) {
                                            Text("笔记", style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
                                            Text(note, style = MaterialTheme.typography.bodySmall)
                                        }
                                    }
                                }
                            }
                            is PublicWrongBank -> HtmlContent(q.title, minHeight = 36)
                        }
                    }
                }

                Surface(
                    shape = MaterialTheme.shapes.medium,
                    color = if (showAnswer) Color(0xFFF0FDF4) else Color(0xFFF3F4F6),
                    border = if (showAnswer) BorderStroke(1.dp, Color(0xFF86EFAC))
                    else BorderStroke(1.dp, Color.LightGray),
                    modifier = Modifier
                        .fillMaxWidth()
                        .then(
                            if (!showAnswer) Modifier.clickable { reviewViewModel.toggleAnswer() }
                            else Modifier
                        )
                ) {
                    Column(Modifier.padding(horizontal = 10.dp, vertical = 8.dp)) {
                        Text("答案与解析", style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                        if (showAnswer) {
                            when (val q = current) {
                                is UserPrivateWrong -> ReviewAnswerContent(q.answer, q.analysis)
                                is PublicWrongBank -> ReviewAnswerContent(q.answer, q.analysis)
                            }
                        } else {
                            Box(
                                Modifier.fillMaxWidth().height(48.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Icon(Icons.Default.Visibility, null, tint = Color.Gray, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(4.dp))
                                    Text("点击显示答案", style = MaterialTheme.typography.labelSmall, color = Color.Gray)
                                }
                            }
                        }
                    }
                }
            }

            Row(
                Modifier.fillMaxWidth().padding(top = 6.dp, bottom = 4.dp),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically
            ) {
                OutlinedButton(
                    onClick = { reviewViewModel.goPrev() },
                    enabled = currentIndex > 0,
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 4.dp),
                    modifier = Modifier.height(36.dp)
                ) {
                    Icon(Icons.Default.ChevronLeft, null, modifier = Modifier.size(18.dp))
                    Text("上一题", style = MaterialTheme.typography.labelLarge)
                }
                Spacer(Modifier.width(16.dp))
                OutlinedButton(
                    onClick = { reviewViewModel.goNext() },
                    enabled = currentIndex < questions.size - 1,
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 4.dp),
                    modifier = Modifier.height(36.dp)
                ) {
                    Text("下一题", style = MaterialTheme.typography.labelLarge)
                    Icon(Icons.Default.ChevronRight, null, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}

@Composable
private fun ReviewTagChip(text: String) {
    AssistChip(
        onClick = {},
        label = {
            Text(text, style = MaterialTheme.typography.labelSmall, maxLines = 1)
        },
        modifier = Modifier.height(26.dp),
        border = AssistChipDefaults.assistChipBorder(enabled = true)
    )
}

@Composable
private fun ReviewAnswerContent(answer: String?, analysis: String?) {
    Text("答案", style = MaterialTheme.typography.labelSmall)
    if (hasContent(answer)) {
        HtmlContent(answer!!, minHeight = 36)
    } else {
        Text("（暂无答案）", style = MaterialTheme.typography.bodySmall, color = Color.Gray)
    }
    if (hasContent(analysis)) {
        Spacer(Modifier.height(6.dp))
        Text("解析", style = MaterialTheme.typography.labelSmall)
        HtmlContent(analysis!!, minHeight = 36)
    }
}
