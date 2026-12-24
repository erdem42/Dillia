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
newBuildDir.asFile.mkdirs()
if (System.getProperty("os.name").lowercase().contains("win")) {
    runCatching {
        ProcessBuilder("compact", "/u", newBuildDir.asFile.absolutePath)
            .redirectErrorStream(true)
            .start()
            .waitFor()
    }
}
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
