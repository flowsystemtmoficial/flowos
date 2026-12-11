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

// camera_android_camerax (CameraX) 0.7.x referencia CallbackToFutureAdapter via anotação de
// tipo (@NonNull) em camera-core, mas o próprio build.gradle do plugin não declara
// androidx.concurrent:concurrent-futures como dependência — o javac falha com "class file for
// androidx.concurrent.futures.CallbackToFutureAdapter not found". Adicionar só no app não
// resolve porque o plugin é um subproject Gradle separado com seu próprio classpath; força a
// dependência em todos os subprojects (inclusive os dos plugins do pub) via afterEvaluate.
subprojects {
    val addConcurrentFuturesDep: () -> Unit = {
        if (project.configurations.findByName("implementation") != null) {
            dependencies.add("implementation", "androidx.concurrent:concurrent-futures:1.2.0")
        }
    }
    // :app já pode estar totalmente avaliado neste ponto (evaluationDependsOn acima força isso
    // pra quem depende dele) — afterEvaluate em um projeto já avaliado lança exceção.
    if (project.state.executed) {
        addConcurrentFuturesDep()
    } else {
        afterEvaluate { addConcurrentFuturesDep() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
