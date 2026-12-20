import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The signing key lives outside the repo. See tool/key.
val keyFolder = File(System.getenv("JODJANG_KEYS") ?: "${System.getProperty("user.home")}/.keys/jodjang")
val signing = Properties().apply {
    val file = File(keyFolder, "key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasKey = signing.getProperty("storeFile")?.let { File(it).exists() } ?: false

android {
    namespace = "com.promptjang.jodjang"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.promptjang.jodjang"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasKey) {
            create("release") {
                storeFile = File(signing.getProperty("storeFile"))
                storePassword = signing.getProperty("storePassword")
                keyAlias = signing.getProperty("keyAlias")
                keyPassword = signing.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
        }
        // Signed like a release, so that either can be installed over the other
        // without losing data. Without the key it gets the debug key.
        maybeCreate("profile").apply {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
}

// Some packages bring code for x86 devices, but Flutter's own is only built
// for ARM. With half of it such a device would install the app and crash.
androidComponents {
    onVariants(selector().withBuildType("release")) {
        it.packaging.jniLibs.excludes.addAll("lib/x86/**", "lib/x86_64/**")
    }
}

// Never an unsigned release, or one signed with the wrong key.
gradle.taskGraph.whenReady {
    if (!hasKey && allTasks.any { it.project == project && it.name in setOf("packageRelease", "bundleRelease") }) {
        throw GradleException("No signing key in $keyFolder. Make one with 'tool/key new', or put a copy back with 'tool/key restore'.")
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Reads the QR of slips. Only the library itself (@aar): what it brings in
    // is for reading from a camera. From 3.2.0 on it wants compileSdk 37.
    implementation("io.github.zxing-cpp:android:3.1.1@aar")

    // Reads the text of slips, with the models in assets/tessdata.
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0@aar")
}

flutter {
    source = "../.."
}
