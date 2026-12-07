package com.fetu.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import java.io.ByteArrayOutputStream

/**
 * Помощник списка установленных приложений для Per-App Split Tunneling (Android).
 *
 * Работает в рамках `<queries>` (`MAIN` + `LAUNCHER` / `LEANBACK_LAUNCHER`)
 * без разрешения `QUERY_ALL_PACKAGES` (совместимо с правилами Google Play).
 */
internal object InstalledAppsHelper {
    fun loadInstalledApps(context: Context, includeSystem: Boolean): List<Map<String, Any>> {
        val pm = context.packageManager
        val selfPkg = context.packageName
        val resolveMap = linkedMapOf<String, ResolveInfo>()

        val categories = listOf(Intent.CATEGORY_LAUNCHER, Intent.CATEGORY_LEANBACK_LAUNCHER)
        for (category in categories) {
            val intent = Intent(Intent.ACTION_MAIN).addCategory(category)
            val resolved = runCatching { queryIntentActivities(pm, intent) }.getOrDefault(emptyList())
            for (info in resolved) {
                val pkg = info.activityInfo?.packageName ?: continue
                if (pkg == selfPkg || resolveMap.containsKey(pkg)) continue
                resolveMap[pkg] = info
            }
        }

        val items = mutableListOf<Map<String, Any>>()
        for ((pkg, info) in resolveMap) {
            val appInfo = info.activityInfo?.applicationInfo
            val isSystem = appInfo != null &&
                (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (appInfo.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            if (!includeSystem && isSystem) continue
            if (!hasInternetPermissionIfKnown(pm, pkg)) continue

            val label = runCatching { info.loadLabel(pm)?.toString()?.trim() }
                .getOrNull()
                ?.takeIf { it.isNotEmpty() }
                ?: pkg
            items.add(
                mapOf(
                    "packageName" to pkg,
                    "label" to label,
                    "isSystem" to isSystem,
                ),
            )
        }
        items.sortBy { (it["label"] as? String ?: "").lowercase() }
        return items
    }

    fun loadAppIconPng(context: Context, packageName: String, sizePx: Int = 72): ByteArray? {
        if (packageName.isBlank()) return null
        val pm = context.packageManager
        val drawable = runCatching { pm.getApplicationIcon(packageName) }.getOrNull() ?: return null
        return runCatching {
            val bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            try {
                val canvas = Canvas(bitmap)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                ByteArrayOutputStream().use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 90, out)
                    out.toByteArray()
                }
            } finally {
                bitmap.recycle()
            }
        }.getOrNull()
    }

    private fun queryIntentActivities(pm: PackageManager, intent: Intent): List<ResolveInfo> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(
                intent,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_ALL.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }
    }

    private fun hasInternetPermissionIfKnown(pm: PackageManager, packageName: String): Boolean {
        val pkgInfo = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
            }
        }.getOrNull() ?: return true
        val permissions = pkgInfo.requestedPermissions ?: return false
        return permissions.contains(Manifest.permission.INTERNET)
    }
}
