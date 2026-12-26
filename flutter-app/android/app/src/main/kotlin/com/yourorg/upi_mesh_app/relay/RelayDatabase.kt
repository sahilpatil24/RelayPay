package com.yourorg.upi_mesh_app.relay

import android.content.Context
import androidx.room.*

@Entity(tableName = "packets")
data class PacketEntity(
    @PrimaryKey val txId: String,
    val version: Int,
    val keyId: String,
    val fundingSource: String,
    val createdAt: Long,
    val expiresAt: Long,
    val maxHops: Int,
    val hopCount: Int,
    val ciphertext: String,
    val signature: String,
    val direction: String, // SENT, RECEIVED, RELAYED
    val route: String, // internet, sms, ble
    val status: String, // PENDING, SETTLED, REJECTED, EXPIRED
    val localAmount: Double?,
    val localCounterparty: String?,
    val localRemarks: String?,
    val uploadAttempts: Int = 0,
    val nextRetryAt: Long = 0L,
    val lastError: String? = null,
    val originatingPhone: String? = null,
    val receiptJson: String? = null,
    val updatedAt: Long = System.currentTimeMillis()
)

@Entity(tableName = "seen_packets")
data class SeenPacketEntity(
    @PrimaryKey val txId: String,
    val seenAt: Long,
    val expiresAt: Long
)

@Dao
interface RelayDao {
    @Query("SELECT * FROM packets ORDER BY createdAt DESC")
    suspend fun getAllPackets(): List<PacketEntity>

    @Query("SELECT * FROM packets WHERE txId = :txId LIMIT 1")
    suspend fun getPacket(txId: String): PacketEntity?

    @Query("SELECT * FROM packets WHERE status = 'PENDING' AND expiresAt > :now AND nextRetryAt <= :now ORDER BY createdAt ASC")
    suspend fun getPendingForUpload(now: Long): List<PacketEntity>

    @Query("SELECT * FROM packets WHERE status = 'PENDING' AND fundingSource = 'OFFLINE_WALLET' AND expiresAt > :now AND hopCount < maxHops")
    suspend fun getPendingForBleRelay(now: Long): List<PacketEntity>

    @Query("SELECT * FROM packets WHERE status = 'PENDING' AND direction = 'SENT' AND expiresAt > :now")
    suspend fun getPendingSentForReceiptPoll(now: Long): List<PacketEntity>

    @Query("SELECT * FROM packets WHERE receiptJson IS NOT NULL ORDER BY updatedAt DESC LIMIT 30")
    suspend fun getRecentWithReceipts(): List<PacketEntity>

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun insertPacketIgnore(packet: PacketEntity): Long

    @Update
    suspend fun updatePacket(packet: PacketEntity)

    @Query("UPDATE packets SET status = 'EXPIRED', updatedAt = :now WHERE status = 'PENDING' AND expiresAt <= :now")
    suspend fun markExpired(now: Long): Int

    @Query("SELECT EXISTS(SELECT 1 FROM seen_packets WHERE txId = :txId)")
    suspend fun isSeen(txId: String): Boolean

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun markSeen(seen: SeenPacketEntity)

    @Query("DELETE FROM seen_packets WHERE expiresAt < :cutoff")
    suspend fun pruneSeen(cutoff: Long)

    @Query("DELETE FROM packets WHERE status IN ('SETTLED', 'REJECTED', 'EXPIRED') AND updatedAt < :cutoff")
    suspend fun pruneOldPackets(cutoff: Long)
}

@Database(entities = [PacketEntity::class, SeenPacketEntity::class], version = 1, exportSchema = false)
abstract class RelayDatabase : RoomDatabase() {
    abstract fun relayDao(): RelayDao

    companion object {
        @Volatile
        private var INSTANCE: RelayDatabase? = null

        fun getInstance(context: Context): RelayDatabase {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    RelayDatabase::class.java,
                    "relay_pay.db"
                ).build().also { INSTANCE = it }
            }
        }
    }
}
