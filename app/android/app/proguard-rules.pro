# 四生云铁助手 · ProGuard 规则（P1-11：release 开启 minify 后必需）
# Flutter 引擎与插件的标准保留规则
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class androidx.annotation.** { *; }

# 本项目 Kotlin 桥接类（MethodChannel 通过反射/名称调用，不能混淆）
-keep class com.sisheng.sisheng_yuntie.** { *; }

# encrypt / pointycastle 通过反射构造 ASN.1 对象，保留其内容
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**
-keep class org.apache.harmony.** { *; }
-dontwarn org.apache.harmony.**
