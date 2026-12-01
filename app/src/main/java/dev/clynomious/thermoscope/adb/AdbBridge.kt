package dev.clynomious.thermoscope.adb

import android.content.ComponentName
import android.content.Context
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.IBinder
import dev.clynomious.thermoscope.BuildConfig
import dev.clynomious.thermoscope.model.AdbStatus
import kotlinx.coroutines.suspendCancellableCoroutine
import rikka.shizuku.Shizuku
import java.util.concurrent.Executors
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

class AdbUnavailableException(message: String) : IllegalStateException(message)

/**
 * ADB is intentionally mediated by Shizuku/Sui. A regular Android app cannot spawn `adb shell`
 * directly; this binds a user-approved service that has the shell (UID 2000) or root identity.
 */
class AdbBridge(context: Context) {
    private val appContext = context.applicationContext
    private val executor = Executors.newSingleThreadExecutor()
    private val userServiceArgs = Shizuku.UserServiceArgs(
        ComponentName(appContext.packageName, ShellUserService::class.java.name)
    )
        .processNameSuffix("thermoscope_adb")
        .tag("thermoscope-adb-v1")
        .version(BuildConfig.VERSION_CODE)
        .debuggable(BuildConfig.DEBUG)
        .daemon(false)

    fun status(): AdbStatus = try {
        if (!Shizuku.pingBinder()) {
            AdbStatus.NotRunning
        } else if (Shizuku.isPreV11()) {
            AdbStatus.Unavailable("Shizuku versi ini terlalu lama; perlu API v11 atau lebih baru.")
        } else if (Shizuku.checkSelfPermission() != PackageManager.PERMISSION_GRANTED) {
            AdbStatus.PermissionNeeded
        } else {
            AdbStatus.Ready(Shizuku.getUid())
        }
    } catch (error: Throwable) {
        AdbStatus.Unavailable(error.message ?: "Binder Shizuku tidak tersedia.")
    }

    /** Opens Shizuku's explicit per-app permission dialog when its binder is running. */
    fun requestAccess(): AdbStatus {
        val current = status()
        if (current is AdbStatus.PermissionNeeded) {
            runCatching { Shizuku.requestPermission(REQUEST_CODE) }
        }
        return status()
    }

    suspend fun execute(command: String): String {
        when (val current = status()) {
            is AdbStatus.Ready -> Unit
            AdbStatus.NotRunning -> throw AdbUnavailableException(
                "Shizuku belum berjalan. Aktifkan melalui Wireless debugging atau USB debugging."
            )
            AdbStatus.PermissionNeeded -> throw AdbUnavailableException(
                "Izin Shizuku untuk ThermoScope belum diberikan."
            )
            is AdbStatus.Unavailable -> throw AdbUnavailableException(current.message)
            AdbStatus.Checking -> throw AdbUnavailableException("Memeriksa koneksi ADB.")
        }
        return suspendCancellableCoroutine { continuation ->
            lateinit var connection: ServiceConnection
            connection = object : ServiceConnection {
                override fun onServiceConnected(name: ComponentName, binder: IBinder) {
                    executor.execute {
                        try {
                            val service = IShellService.Stub.asInterface(binder)
                                ?: throw AdbUnavailableException("UserService ADB tidak dapat dihubungkan.")
                            val output = service.execute(command)
                            if (continuation.isActive) continuation.resume(output)
                        } catch (error: Throwable) {
                            if (continuation.isActive) continuation.resumeWithException(error)
                        } finally {
                            runCatching {
                                Shizuku.unbindUserService(userServiceArgs, connection, false)
                            }
                        }
                    }
                }

                override fun onServiceDisconnected(name: ComponentName) {
                    if (continuation.isActive) {
                        continuation.resumeWithException(
                            AdbUnavailableException("Koneksi ADB/Shizuku terputus.")
                        )
                    }
                }
            }
            try {
                Shizuku.bindUserService(userServiceArgs, connection)
            } catch (error: Throwable) {
                if (continuation.isActive) continuation.resumeWithException(error)
            }
            continuation.invokeOnCancellation {
                runCatching { Shizuku.unbindUserService(userServiceArgs, connection, false) }
            }
        }
    }

    fun close() {
        runCatching { Shizuku.unbindUserService(userServiceArgs, null, true) }
        executor.shutdownNow()
    }

    private companion object {
        const val REQUEST_CODE = 41_021
    }
}
