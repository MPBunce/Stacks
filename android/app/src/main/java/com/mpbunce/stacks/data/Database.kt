package com.mpbunce.stacks.data

import android.content.Context
import androidx.room.Dao
import androidx.room.Database
import androidx.room.Delete
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.Update
import com.mpbunce.stacks.core.Budget
import com.mpbunce.stacks.core.Expense
import com.mpbunce.stacks.core.RecurringExpense
import com.mpbunce.stacks.core.SavingsGoal
import com.mpbunce.stacks.core.Subcategory
import kotlinx.coroutines.flow.Flow

@Dao
interface BudgetDao {
    @Query("SELECT * FROM budget ORDER BY createdAt, id") fun observe(): Flow<List<Budget>>
    @Insert suspend fun insert(b: Budget): Long
    @Insert suspend fun insertAll(b: List<Budget>)
    @Update suspend fun update(b: Budget)
    @Delete suspend fun delete(b: Budget)
}

@Dao
interface ExpenseDao {
    @Query("SELECT * FROM expense ORDER BY date DESC, id DESC") fun observe(): Flow<List<Expense>>
    @Query("SELECT * FROM expense WHERE budgetId = :budgetId") suspend fun forBudget(budgetId: Long): List<Expense>
    @Query("SELECT recurringKey FROM expense WHERE recurringKey != ''") suspend fun recurringKeys(): List<String>
    @Insert suspend fun insert(e: Expense): Long
    @Insert suspend fun insertAll(e: List<Expense>)
    @Update suspend fun update(e: Expense)
    @Delete suspend fun delete(e: Expense)
    @Delete suspend fun deleteAll(e: List<Expense>)
    @Query("UPDATE expense SET goalId = NULL WHERE goalId = :goalId") suspend fun detachGoal(goalId: Long)
    @Query("UPDATE expense SET subcategoryId = NULL WHERE subcategoryId = :subId") suspend fun detachSubcategory(subId: Long)
}

@Dao
interface SubcategoryDao {
    @Query("SELECT * FROM subcategory ORDER BY createdAt, id") fun observe(): Flow<List<Subcategory>>
    @Insert suspend fun insert(s: Subcategory): Long
    @Update suspend fun update(s: Subcategory)
    @Delete suspend fun delete(s: Subcategory)
    @Query("DELETE FROM subcategory WHERE budgetId = :budgetId") suspend fun deleteForBudget(budgetId: Long)
}

@Dao
interface RecurringDao {
    @Query("SELECT * FROM recurring ORDER BY id") fun observe(): Flow<List<RecurringExpense>>
    @Query("SELECT * FROM recurring") suspend fun all(): List<RecurringExpense>
    @Insert suspend fun insert(r: RecurringExpense): Long
    @Update suspend fun update(r: RecurringExpense)
    @Update suspend fun updateAll(r: List<RecurringExpense>)
    @Delete suspend fun delete(r: RecurringExpense)
    @Query("DELETE FROM recurring WHERE budgetId = :budgetId") suspend fun deleteForBudget(budgetId: Long)
}

@Dao
interface GoalDao {
    @Query("SELECT * FROM goal ORDER BY createdAt, id") fun observe(): Flow<List<SavingsGoal>>
    @Insert suspend fun insert(g: SavingsGoal): Long
    @Update suspend fun update(g: SavingsGoal)
    @Delete suspend fun delete(g: SavingsGoal)
}

@Database(
    entities = [Budget::class, Expense::class, Subcategory::class, RecurringExpense::class, SavingsGoal::class],
    version = 1, exportSchema = true,
)
abstract class StacksDatabase : RoomDatabase() {
    abstract fun budgets(): BudgetDao
    abstract fun expenses(): ExpenseDao
    abstract fun subcategories(): SubcategoryDao
    abstract fun recurring(): RecurringDao
    abstract fun goals(): GoalDao

    companion object {
        @Volatile private var instance: StacksDatabase? = null

        fun get(context: Context): StacksDatabase = instance ?: synchronized(this) {
            instance ?: Room.databaseBuilder(context.applicationContext, StacksDatabase::class.java, "stacks.db")
                .build().also { instance = it }
        }
    }
}
