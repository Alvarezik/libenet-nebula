package app.libenet.nebula

import android.content.Context

/** Privacy defaults apply even when an FCM push arrives before Flutter starts. */
object NebulaNotificationPrivacy {
    private const val PREFS = "nebula_notification_privacy"
    private const val SHOW_TEXT = "show_text"
    private const val SHOW_SENDER = "show_sender"
    private const val SECURE_SCREEN = "secure_screen"

    fun allowText(ctx: Context): Boolean =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(SHOW_TEXT, false)

    fun allowSender(ctx: Context): Boolean =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(SHOW_SENDER, false)

    fun secureScreen(ctx: Context): Boolean =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(SECURE_SCREEN, false)

    fun setSecureScreen(ctx: Context, enabled: Boolean) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putBoolean(SECURE_SCREEN, enabled).apply()
    }

    fun update(ctx: Context, showText: Boolean, showSender: Boolean) {
        val wasMorePermissive =
            (allowText(ctx) && !showText) || (allowSender(ctx) && !showSender)
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putBoolean(SHOW_TEXT, showText)
            .putBoolean(SHOW_SENDER, showSender)
            .apply()
        // Remove old expanded content/history immediately after privacy reduction.
        if (wasMorePermissive) LibeNetNotifier(ctx).clearAllMessages()
    }
}
