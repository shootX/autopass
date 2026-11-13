pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
        // The Mapbox Maps SDK comes only from Mapbox's own repository, which needs a secret token with the
        // DOWNLOADS:READ scope: MAPBOX_DOWNLOADS_TOKEN in ~/.gradle/gradle.properties or the environment (CI secret).
        // Never put it in this repository.
        maven {
            url = uri("https://api.mapbox.com/downloads/v2/releases/maven")
            authentication { create<BasicAuthentication>("basic") }
            credentials {
                username = "mapbox"
                password = providers.gradleProperty("MAPBOX_DOWNLOADS_TOKEN").orNull ?: System.getenv("MAPBOX_DOWNLOADS_TOKEN") ?: ""
            }
            content { includeGroupByRegex("com\\.mapbox.*") }
        }
    }
}
rootProject.name = "Autopass"
include(":app")
