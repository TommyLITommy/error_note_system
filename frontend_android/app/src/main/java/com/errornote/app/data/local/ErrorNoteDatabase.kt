package com.errornote.app.data.local

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import com.errornote.app.data.local.entity.*
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

@Database(
    entities = [
        SubjectEntity::class,
        QuestionTypeEntity::class,
        PublicWrongEntity::class,
        PrivateWrongEntity::class,
    ],
    version = 2,
    exportSchema = false
)
abstract class ErrorNoteDatabase : RoomDatabase() {

    abstract fun errorNoteDao(): ErrorNoteDao

    companion object {
        @Volatile
        private var instance: ErrorNoteDatabase? = null

        fun getInstance(context: Context): ErrorNoteDatabase {
            return instance ?: synchronized(this) {
                instance ?: Room.databaseBuilder(
                    context.applicationContext,
                    ErrorNoteDatabase::class.java,
                    "error_note.db"
                )
                    .fallbackToDestructiveMigration()
                    .build()
                    .also {
                        instance = it
                        CoroutineScope(Dispatchers.IO).launch {
                            LocalSeedData.seedIfEmpty(it.errorNoteDao())
                        }
                    }
            }
        }
    }
}
