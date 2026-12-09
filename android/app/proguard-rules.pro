# Правила R8 / ProGuard для релизной сборки Fetu.

# Libbox (sing-box JNI / gomobile) — дублируем на случай сборки без consumer-rules.
-keep class go.** { *; }
-keep class io.nekohasekai.** { *; }

# Нативные компоненты Fetu, вызываемые системой, виджетами и JNI.
# Пакет sing-box держим целиком: мост реализует интерфейс libbox, который
# вызывается из Go по именам методов.
-keep class com.fetu.app.tunnel.singbox.** { *; }
-keep class com.fetu.app.FetuVpnService { *; }
-keep class com.fetu.app.MainActivity { *; }
-keep class com.fetu.app.QuickActionActivity { *; }
-keep class com.fetu.app.QuickActionReceiver { *; }
-keep class com.fetu.app.FetuTileService { *; }
-keep class com.fetu.app.FetuWidgetProvider { *; }
-keep class com.fetu.app.TunnelBootReceiver { *; }

# Rust ищет класс JNI и метод защиты сокета по фиксированным именам.
-keep class com.shoesproxy.ShoesNative { native <methods>; }
-keepclassmembers class com.fetu.app.tunnel.ShoesTunnelEngine$SocketProtect {
    boolean protect(int);
}

# Flutter embedding & AndroidX Window.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class androidx.window.layout.** { *; }

# Шифрование хранилища (flutter_secure_storage / Tink).
-keepclassmembers class * extends com.google.crypto.tink.shaded.protobuf.GeneratedMessageLite { *; }

-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn com.google.android.play.core.**
