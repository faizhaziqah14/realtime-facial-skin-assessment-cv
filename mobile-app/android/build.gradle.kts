allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

subprojects {
    if (state.executed) {
        // If the project is already evaluated, apply it instantly
        if (hasProperty("android")) {
            val androidExt = extensions.findByName("android") as? com.android.build.gradle.BaseExtension
            if (androidExt != null && androidExt.namespace == null) {
                androidExt.namespace = group.toString()
            }
        }
    } else {
        // If it is not evaluated yet, wait for it
        afterEvaluate {
            if (hasProperty("android")) {
                val androidExt = extensions.findByName("android") as? com.android.build.gradle.BaseExtension
                if (androidExt != null && androidExt.namespace == null) {
                    androidExt.namespace = group.toString()
                }
            }
        }
    }
}

