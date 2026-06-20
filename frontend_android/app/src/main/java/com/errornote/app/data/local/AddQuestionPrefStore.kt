package com.errornote.app.data.local

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

/** 记住导入错题时上次选择的科目、题型、难度 */
object AddQuestionPrefStore {

    private val KEY_SUBJECT = intPreferencesKey("add_last_subject_id")
    private val KEY_TYPE = intPreferencesKey("add_last_question_type_id")
    private val KEY_DIFFICULTY = intPreferencesKey("add_last_difficulty")

    data class Saved(
        val subjectId: Int? = null,
        val questionTypeId: Int? = null,
        val difficulty: Int = 3
    )

    suspend fun load(context: Context): Saved {
        return context.errorNotePrefs.data.map { prefs ->
            Saved(
                subjectId = prefs[KEY_SUBJECT],
                questionTypeId = prefs[KEY_TYPE],
                difficulty = prefs[KEY_DIFFICULTY] ?: 3
            )
        }.first()
    }

    suspend fun save(context: Context, subjectId: Int, questionTypeId: Int, difficulty: Int) {
        context.errorNotePrefs.edit { prefs ->
            prefs[KEY_SUBJECT] = subjectId
            prefs[KEY_TYPE] = questionTypeId
            prefs[KEY_DIFFICULTY] = difficulty
        }
    }
}
