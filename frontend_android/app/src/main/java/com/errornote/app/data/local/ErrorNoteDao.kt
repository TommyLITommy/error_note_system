package com.errornote.app.data.local

import androidx.room.*
import com.errornote.app.data.local.entity.*

@Dao
interface ErrorNoteDao {

    @Query("SELECT * FROM subjects ORDER BY sort_order")
    suspend fun getAllSubjects(): List<SubjectEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertSubjects(subjects: List<SubjectEntity>)

    @Query("DELETE FROM subjects")
    suspend fun clearSubjects()

    @Query("SELECT * FROM question_types WHERE subject_id = :subjectId ORDER BY sort_order")
    suspend fun getQuestionTypesBySubject(subjectId: Int): List<QuestionTypeEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertQuestionTypes(types: List<QuestionTypeEntity>)

    @Query("DELETE FROM question_types WHERE subject_id = :subjectId")
    suspend fun clearQuestionTypesForSubject(subjectId: Int)

    @Query(
        """
        SELECT COUNT(*) FROM public_wrongs
        WHERE (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        """
    )
    suspend fun countPublicWrongs(subjectId: Int?, typeId: Int?): Int

    @Query(
        """
        SELECT * FROM public_wrongs
        WHERE (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        ORDER BY id DESC
        LIMIT :limit OFFSET :skip
        """
    )
    suspend fun queryPublicWrongs(subjectId: Int?, typeId: Int?, skip: Int, limit: Int): List<PublicWrongEntity>

    @Query(
        """
        SELECT * FROM public_wrongs
        WHERE (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        ORDER BY id DESC
        LIMIT :limit
        """
    )
    suspend fun queryPublicWrongsForExport(subjectId: Int?, typeId: Int?, limit: Int): List<PublicWrongEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertPublicWrongs(wrongs: List<PublicWrongEntity>)

    @Query("SELECT * FROM public_wrongs WHERE id = :id")
    suspend fun getPublicWrongById(id: Int): PublicWrongEntity?

    @Query("SELECT * FROM public_wrongs WHERE question_id = :questionId LIMIT 1")
    suspend fun getPublicWrongByQuestionId(questionId: Int): PublicWrongEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertPublicWrong(wrong: PublicWrongEntity)

    @Query("DELETE FROM public_wrongs WHERE id = :id")
    suspend fun deletePublicWrong(id: Int)

    @Query("DELETE FROM public_wrongs")
    suspend fun clearPublicWrongs()

    @Query(
        """
        SELECT COUNT(*) FROM private_wrongs
        WHERE user_id = :userId
          AND (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        """
    )
    suspend fun countPrivateWrongs(userId: Int, subjectId: Int?, typeId: Int?): Int

    @Query(
        """
        SELECT * FROM private_wrongs
        WHERE user_id = :userId
          AND (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        ORDER BY id DESC
        LIMIT :limit OFFSET :skip
        """
    )
    suspend fun queryPrivateWrongs(userId: Int, subjectId: Int?, typeId: Int?, skip: Int, limit: Int): List<PrivateWrongEntity>

    @Query(
        """
        SELECT * FROM private_wrongs
        WHERE user_id = :userId
          AND (:subjectId IS NULL OR subject_id = :subjectId)
          AND (:typeId IS NULL OR question_type_id = :typeId)
        ORDER BY id DESC
        LIMIT :limit
        """
    )
    suspend fun queryPrivateWrongsForExport(userId: Int, subjectId: Int?, typeId: Int?, limit: Int): List<PrivateWrongEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertPrivateWrongs(wrongs: List<PrivateWrongEntity>)

    @Query("SELECT * FROM private_wrongs WHERE id = :id")
    suspend fun getPrivateWrongById(id: Int): PrivateWrongEntity?

    @Query("SELECT * FROM private_wrongs WHERE user_id = :userId AND question_id = :questionId LIMIT 1")
    suspend fun getPrivateWrongByQuestionId(userId: Int, questionId: Int): PrivateWrongEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertPrivateWrong(wrong: PrivateWrongEntity)

    @Query("DELETE FROM private_wrongs WHERE id = :id")
    suspend fun deletePrivateWrong(id: Int)

    @Query("DELETE FROM private_wrongs WHERE user_id = :userId")
    suspend fun clearPrivateWrongsForUser(userId: Int)

    @Query("SELECT COALESCE(MAX(id), 0) FROM public_wrongs")
    suspend fun maxPublicWrongId(): Int

    @Query("SELECT COALESCE(MAX(id), 0) FROM private_wrongs")
    suspend fun maxPrivateWrongId(): Int

    @Query("SELECT COALESCE(MAX(question_id), 100) FROM public_wrongs")
    suspend fun maxQuestionIdFromPublic(): Int

    @Query("SELECT COALESCE(MAX(question_id), 100) FROM private_wrongs")
    suspend fun maxQuestionIdFromPrivate(): Int

    @Query("SELECT COUNT(*) FROM subjects")
    suspend fun subjectCount(): Int
}
