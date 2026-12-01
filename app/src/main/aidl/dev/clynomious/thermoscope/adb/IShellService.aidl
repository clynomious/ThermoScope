package dev.clynomious.thermoscope.adb;

/**
 * A tiny, explicitly bounded command surface running inside a Shizuku UserService.
 * The calling app never receives a generic root shell.
 */
interface IShellService {
    String execute(String command) = 1;
    // Reserved by Shizuku UserService. This is mapped to the service destroy transaction.
    void destroy() = 16777114;
}
