plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.devtools.ksp")
}

android {
    namespace = "com.errornote.app"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.errornote.app"
        minSdk = 26
        targetSdk = 34
        versionCode = 1
        versionName = "1.0.0"

        // 后端 API 基地址：模拟器访问宿主机 localhost 需用 10.0.2.2
        // 真机调试请改为电脑局域网 IP，例如 http://192.168.1.100:8000/api/
        buildConfigField("String", "API_BASE_URL", "\"http://10.0.2.2:8000/api/\"")
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    composeOptions {
        kotlinCompilerExtensionVersion = "1.5.8"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

dependencies {
    // Jetpack Compose UI
    val composeBom = platform("androidx.compose:compose-bom:2024.02.00")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.8.2")
    implementation("androidx.core:core-ktx:1.12.0")

    // 导航组件：对应 Web 端 react-router-dom
    implementation("androidx.navigation:navigation-compose:2.7.7")

    // ViewModel 与生命周期
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.7.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.7.0")

    // 网络请求：对应 Web 端 axios
    implementation("com.squareup.retrofit2:retrofit:2.9.0")
    implementation("com.squareup.retrofit2:converter-gson:2.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("com.squareup.okhttp3:logging-interceptor:4.12.0")

    // 本地存储 Token：对应 Web 端 localStorage
    implementation("androidx.datastore:datastore-preferences:1.0.0")

    // 读取照片 EXIF 方向
    implementation("androidx.exifinterface:exifinterface:1.3.7")

    // Room 本地数据库：离线缓存与内置种子数据
    val roomVersion = "2.6.1"
    implementation("androidx.room:room-runtime:$roomVersion")
    implementation("androidx.room:room-ktx:$roomVersion")
    ksp("androidx.room:room-compiler:$roomVersion")

    // HTML 渲染：对应 Web 端 HtmlContent 组件
    implementation("com.google.accompanist:accompanist-webview:0.32.0")

    debugImplementation("androidx.compose.ui:ui-tooling")
}
