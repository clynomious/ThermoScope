package dev.clynomious.thermoscope.adb

import java.io.BufferedReader
import java.io.InputStreamReader
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.system.exitProcess

/**
 * Created by Shizuku in an app_process with shell/root identity. It is never exported as an
 * Android Service; only the calling app can bind it through the Shizuku API.
 */
class ShellUserService : IShellService.Stub() {
    override fun execute(command: String): String {
        if (command.isBlank()) return ""
        if (command.length > MAX_COMMAND_LENGTH) return "__THERMOSCOPE_ERROR__: command too long"

        val readerExecutor = Executors.newSingleThreadExecutor()
        return try {
            val process = ProcessBuilder("/system/bin/sh", "-c", command)
                .redirectErrorStream(true)
                .start()
            val output = readerExecutor.submit(Callable { readBounded(process) })
            val completed = process.waitFor(COMMAND_TIMEOUT_SECONDS, TimeUnit.SECONDS)
            if (!completed) {
                process.destroyForcibly()
                "__THERMOSCOPE_ERROR__: command timed out after ${COMMAND_TIMEOUT_SECONDS}s\n${output.get()}"
            } else {
                val text = output.get(2, TimeUnit.SECONDS)
                if (process.exitValue() == 0) text else "__THERMOSCOPE_EXIT_${process.exitValue()}__\n$text"
            }
        } catch (error: Throwable) {
            "__THERMOSCOPE_ERROR__: ${error.message ?: error.javaClass.simpleName}"
        } finally {
            readerExecutor.shutdownNow()
        }
    }

    private fun readBounded(process: Process): String {
        val output = StringBuilder()
        BufferedReader(InputStreamReader(process.inputStream)).use { reader ->
            val buffer = CharArray(4_096)
            while (true) {
                val read = reader.read(buffer)
                if (read < 0) break
                val remaining = MAX_OUTPUT_LENGTH - output.length
                if (remaining > 0) output.append(buffer, 0, minOf(read, remaining))
            }
        }
        return output.toString()
    }

    override fun destroy() {
        exitProcess(0)
    }

    private companion object {
        const val MAX_COMMAND_LENGTH = 8_192
        const val MAX_OUTPUT_LENGTH = 256_000
        const val COMMAND_TIMEOUT_SECONDS = 20L
    }
}
