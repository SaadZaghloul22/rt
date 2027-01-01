plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The universal APK is only for the emulator tests: leave the 32-bit engine out of it so it stays small.
val testApk = gradle.startParameter.taskNames.any { it.contains("assemble", ignoreCase = true) }

android {
    namespace = "com.quranrecall.hifz"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.quranrecall.hifz"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    androidResources {
        noCompress += "onnx" // the speech engine reads it in place
    }

    packaging {
        jniLibs {
            excludes += "lib/x86/**" // Flutter has no 32-bit x86 build
            if (testApk) excludes += "lib/armeabi-v7a/**"
        }
    }

    buildTypes {
        release {
            // Left unsigned on purpose: the AAB is signed afterwards with the Play upload key,
            // which never enters this repository.
            signingConfig = null
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.24.3")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
