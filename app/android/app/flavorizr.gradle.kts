import com.android.build.gradle.AppExtension

val android = project.extensions.getByType(AppExtension::class.java)

android.apply {
    flavorDimensions("app")

    productFlavors {
        create("dev") {
            dimension = "app"
            applicationId = "dev.berete.dwinoai.dev"
            resValue(type = "string", name = "app_name", value = "Dwino AI Dev")
        }
        create("staging") {
            dimension = "app"
            applicationId = "dev.berete.dwinoai.staging"
            resValue(type = "string", name = "app_name", value = "Dwino AI Staging")
        }
        create("production") {
            dimension = "app"
            applicationId = "dev.berete.dwinoai"
            resValue(type = "string", name = "app_name", value = "Dwino AI")
        }
    }

    buildFeatures.resValues = true
}