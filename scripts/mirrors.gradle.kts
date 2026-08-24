// Gradle 插件仓库镜像：plugins.gradle.org 在此网络下会挂死，
// 统一优先走阿里云镜像，失败自动回退官方源。
// 注意：不要在这里给 allprojects 加仓库（模板使用 PREFER_SETTINGS 模式会报错）。
beforeSettings {
    pluginManagement.repositories {
        maven { url = uri("https://maven.aliyun.com/repository/gradle-plugin") }
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
        gradlePluginPortal()
        google()
        mavenCentral()
    }
}
