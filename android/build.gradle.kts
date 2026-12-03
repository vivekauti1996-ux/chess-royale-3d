allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Older Flutter plugins (e.g. native engines) may not declare an Android namespace,
// which AGP 8 requires. Provide one when it is missing.
subprojects {
    plugins.withId("com.android.library") {
        val ext = extensions.getByName("android")
        try {
            val current = ext.javaClass.getMethod("getNamespace").invoke(ext)
            if (current == null) {
                val ns = if (project.group.toString().isNotEmpty()) project.group.toString() else "plugin." + project.name.replace('-', '_')
                ext.javaClass.getMethod("setNamespace", String::class.java).invoke(ext, ns)
            }
        } catch (_: Exception) {
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
