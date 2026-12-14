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

fun Project.forceCompileSdk36() {
    val androidExt = extensions.findByName("android") ?: return
    runCatching {
        androidExt.javaClass
            .getMethod("setCompileSdkVersion", Int::class.javaPrimitiveType)
            .invoke(androidExt, 36)
    }.onFailure {
        runCatching {
            androidExt.javaClass
                .getMethod("setCompileSdk", Integer::class.java)
                .invoke(androidExt, 36)
        }
    }
}

subprojects {
    if (state.executed) {
        forceCompileSdk36()
    } else {
        afterEvaluate { forceCompileSdk36() }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
