package com.errornote.app.ui.components

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.errornote.app.data.DifficultyConstants
import com.errornote.app.data.UserConstants
import com.errornote.app.data.model.CurrentUser
import com.errornote.app.data.model.PublicWrongBank
import com.errornote.app.data.model.UserPrivateWrong
import com.errornote.app.ui.viewmodel.AppViewModel

/**
 * 用户切换器，对应 Web 端 components/UserSwitcher.tsx。
 * 下拉选择管理员或访客 Token。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun UserSwitcher(
    user: CurrentUser?,
    loading: Boolean,
    currentToken: String,
    onSwitchToken: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    var expanded by remember { mutableStateOf(false) }

    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(12.dp)
    ) {
        Text("当前账号", style = MaterialTheme.typography.labelSmall, color = Color.Gray)
        Spacer(Modifier.height(4.dp))

        if (loading) {
            CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                AssistChip(
                    onClick = {},
                    label = { Text(if (user?.isAdmin == true) "管理员" else "访客") },
                    leadingIcon = {
                        Icon(
                            if (user?.isAdmin == true) Icons.Default.Star else Icons.Default.Person,
                            contentDescription = null,
                            modifier = Modifier.size(16.dp)
                        )
                    }
                )
                Spacer(Modifier.width(8.dp))
                Text(user?.username ?: "-", fontWeight = FontWeight.Medium)
            }
        }

        Spacer(Modifier.height(8.dp))

        ExposedDropdownMenuBox(expanded = expanded, onExpandedChange = { expanded = it }) {
            OutlinedTextField(
                value = UserConstants.USER_ACCOUNTS.find { it.token == currentToken }?.label ?: "选择账号",
                onValueChange = {},
                readOnly = true,
                modifier = Modifier.menuAnchor().fillMaxWidth(),
                trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded) }
            )
            ExposedDropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
                UserConstants.USER_ACCOUNTS.forEach { account ->
                    DropdownMenuItem(
                        text = { Text(account.label) },
                        onClick = {
                            onSwitchToken(account.token)
                            expanded = false
                        }
                    )
                }
            }
        }
    }
    HorizontalDivider()
}

/**
 * 错题卡片，对应 Web 端 components/WrongQuestionCard.tsx。
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun WrongQuestionCard(
    displayIndex: Int,
    title: String,
    difficulty: Int,
    subjectName: String?,
    typeName: String?,
    isPrivate: Boolean,
    collectCount: Int?,
    source: String?,
    personalNote: String?,
    showDelete: Boolean,
    showContribute: Boolean,
    showCollect: Boolean,
    onViewDetail: () -> Unit,
    onContribute: () -> Unit = {},
    onCollect: () -> Unit = {},
    onDelete: () -> Unit = {},
    modifier: Modifier = Modifier
) {
    var showDeleteConfirm by remember { mutableStateOf(false) }

    Card(
        modifier = modifier.fillMaxWidth().padding(vertical = 4.dp),
        elevation = CardDefaults.cardElevation(defaultElevation = 1.dp)
    ) {
        Column(Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
            // 标题行：序号、难度、科目、题型
            FlowRow(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Text(
                    "第 ${displayIndex} 题",
                    style = MaterialTheme.typography.labelMedium,
                    modifier = Modifier.align(Alignment.CenterVertically),
                    maxLines = 1
                )
                AssistChip(onClick = {}, label = {
                    Text(
                        DifficultyConstants.LABELS.getOrElse(difficulty) { "未知" },
                        maxLines = 1,
                        softWrap = false
                    )
                })
                subjectName?.let {
                    AssistChip(onClick = {}, label = {
                        Text(it, maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis)
                    })
                }
                typeName?.let {
                    AssistChip(onClick = {}, label = {
                        Text(it, maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis)
                    })
                }
            }

            Spacer(Modifier.height(8.dp))
            HtmlContent(content = title, minHeight = 40)

            // 个人笔记
            if (!personalNote.isNullOrBlank()) {
                Spacer(Modifier.height(8.dp))
                Surface(color = Color(0xFFFFFBEB), shape = MaterialTheme.shapes.small) {
                    Column(Modifier.padding(8.dp)) {
                        Text("个人笔记", style = MaterialTheme.typography.labelSmall, color = Color(0xFFB45309))
                        Text(personalNote, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }

            Spacer(Modifier.height(4.dp))
            Text(
                if (isPrivate) "来源：${source ?: "-"}" else "被收藏 ${collectCount ?: 0} 次",
                style = MaterialTheme.typography.labelSmall,
                color = Color.Gray
            )

            // 操作按钮
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onViewDetail) {
                    Icon(Icons.Default.Description, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("详情")
                }
                if (showContribute) {
                    TextButton(onClick = onContribute) {
                        Icon(Icons.Default.Share, null, Modifier.size(18.dp))
                        Text("贡献")
                    }
                }
                if (showCollect) {
                    TextButton(onClick = onCollect) {
                        Icon(Icons.Default.ContentCopy, null, Modifier.size(18.dp))
                        Text("划归")
                    }
                }
                if (showDelete) {
                    TextButton(onClick = { showDeleteConfirm = true }) {
                        Icon(Icons.Default.Delete, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.error)
                        Text("删除", color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        }
    }

    if (showDeleteConfirm) {
        AlertDialog(
            onDismissRequest = { showDeleteConfirm = false },
            title = { Text("确认删除") },
            text = {
                Text(
                    if (isPrivate) "删除后仅移除个人错题，不影响公共库"
                    else "删除后仅从公共错题库移除，个人错题库和题库题目不受影响"
                )
            },
            confirmButton = {
                TextButton(onClick = { showDeleteConfirm = false; onDelete() }) { Text("确认") }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteConfirm = false }) { Text("取消") }
            }
        )
    }
}
