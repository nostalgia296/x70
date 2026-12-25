plugins {
    id("com.android.kotlin.multiplatform.library")
    id("org.jetbrains.kotlin.multiplatform")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

kotlin {
    android {
        androidResources.enable = true
        compileSdk {
            version = release(37) {
                minorApiLevel = 0
            }
        }
        minSdk = 26
        namespace = "com.x70.root.shared"
    }

    sourceSets {
        commonMain.dependencies {
            api("io.github.suqi8.coui.kmp:coui-ui:2.3.0")
            api("io.github.suqi8.coui.kmp:coui-preference:2.3.0")
            implementation("io.github.suqi8.coui.kmp:coui-blur:2.3.0")
            implementation("io.github.suqi8.coui.kmp:coui-icons:2.3.0")
            implementation("io.github.suqi8.coui.kmp:coui-squircle:2.3.0")
            implementation("io.github.suqi8.coui.kmp:coui-nav:2.3.0")
            implementation("org.jetbrains.compose.components:components-resources:1.11.1")
            implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.10.2")
            implementation("org.jetbrains.kotlinx:kotlinx-serialization-core:1.11.0")
        }
    }
}

compose.resources {
    publicResClass = true
    packageOfResClass = "com.x70.root.resources"
}
