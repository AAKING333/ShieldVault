package com.shieldvault.app

import android.os.Handler
import android.os.Looper
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

object SecureShareStore {
    data class Entry(
        val bytes: ByteArray,
        val name: String,
        val mimeType: String,
        val expiresAt: Long,
    )

    private val entries = ConcurrentHashMap<String, Entry>()

    fun put(bytes: ByteArray, name: String, mimeType: String): String {
        val token = UUID.randomUUID().toString()
        val expiresAt = System.currentTimeMillis() + 60_000
        val entry = Entry(
            bytes = bytes.copyOf(),
            name = name,
            mimeType = mimeType,
            expiresAt = expiresAt,
        )
        entries[token] = entry
        entries.entries.removeIf { it.value.expiresAt <= System.currentTimeMillis() }
        Handler(Looper.getMainLooper()).postDelayed({
            entries.remove(token, entry)
        }, 60_000)
        return token
    }

    fun peek(token: String): Entry? {
        val entry = entries[token] ?: return null
        if (entry.expiresAt <= System.currentTimeMillis()) {
            entries.remove(token, entry)
            return null
        }
        return entry
    }

    fun remove(token: String) {
        entries.remove(token)
    }

    fun clear() {
        entries.clear()
    }
}
