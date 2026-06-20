package com.errornote.app.data.local

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore

/** 应用级 Preferences DataStore 单例（Token、导入偏好等共用） */
internal val Context.errorNotePrefs: DataStore<Preferences> by preferencesDataStore(
    name = "error_note_prefs"
)
