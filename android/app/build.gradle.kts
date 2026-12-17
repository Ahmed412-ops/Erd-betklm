import com.android.build.api.dsl.ApplicationExtension
import java.awt.Color
import java.awt.RenderingHints
import java.awt.image.BufferedImage
import java.io.ByteArrayInputStream
import java.io.FileInputStream
import java.util.Base64
import java.util.Properties
import javax.imageio.ImageIO

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

extensions.configure<ApplicationExtension> {
    namespace = "com.ahmed412.erd_betklm"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ahmed412.erd_betklm"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    sourceSets {
        getByName("main") {
            // أيقونات بتتولد وقت البناء من assets/logo_base64.txt
            res.directories.add(
                layout.buildDirectory.dir("generated/launcherIcons/res").get().asFile.absolutePath,
            )
        }
    }

    buildTypes {
        getByName("release") {
            // Real signing when android/key.properties exists (CI creates it
            // from GitHub Secrets); debug-signed trial build otherwise.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// اللوجو المختار مضمّن Base64 في assets/logo_base64.txt لأن الرفع
// للريبو نصي فقط؛ المهمة دي بتولّد أيقونات PNG بكل المقاسات
// (mipmap + adaptive foreground) قبل أي بناء أندرويد.
val generateLauncherIcons = tasks.register("generateLauncherIcons") {
    val logoFile = rootProject.file("../assets/logo_base64.txt")
    val outDir = layout.buildDirectory.dir("generated/launcherIcons/res")
    inputs.file(logoFile)
    outputs.dir(outDir)
    doLast {
        val bytes = Base64.getDecoder().decode(logoFile.readText().trim())
        val source = ImageIO.read(ByteArrayInputStream(bytes))
        fun writeIcon(relativePath: String, size: Int) {
            val image = BufferedImage(size, size, BufferedImage.TYPE_INT_RGB)
            val graphics = image.createGraphics()
            graphics.setRenderingHint(
                RenderingHints.KEY_INTERPOLATION,
                RenderingHints.VALUE_INTERPOLATION_BILINEAR,
            )
            graphics.drawImage(source, 0, 0, size, size, null)
            graphics.dispose()
            val file = outDir.get().file(relativePath).asFile
            file.parentFile.mkdirs()
            ImageIO.write(image, "png", file)
        }
        val densities = mapOf(
            "mdpi" to 48,
            "hdpi" to 72,
            "xhdpi" to 96,
            "xxhdpi" to 144,
            "xxxhdpi" to 192,
        )
        for ((density, size) in densities) {
            writeIcon("mipmap-$density/ic_launcher.png", size)
            writeIcon("mipmap-$density/ic_launcher_round.png", size)
        }
        // Adaptive foreground: اللوجو بهامش أمان عشان قص اللانشر
        // ما ياكلش أطراف فقاعة التفكير.
        val fgSize = 432
        val fg = BufferedImage(fgSize, fgSize, BufferedImage.TYPE_INT_RGB)
        val fgGraphics = fg.createGraphics()
        fgGraphics.color = Color(0x0B, 0x3B, 0x4D)
        fgGraphics.fillRect(0, 0, fgSize, fgSize)
        fgGraphics.setRenderingHint(
            RenderingHints.KEY_INTERPOLATION,
            RenderingHints.VALUE_INTERPOLATION_BILINEAR,
        )
        val inset = (fgSize * 0.14).toInt()
        fgGraphics.drawImage(
            source, inset, inset, fgSize - inset * 2, fgSize - inset * 2, null,
        )
        fgGraphics.dispose()
        val fgFile = outDir.get()
            .file("drawable-xxxhdpi/ic_launcher_foreground_png.png").asFile
        fgFile.parentFile.mkdirs()
        ImageIO.write(fg, "png", fgFile)
    }
}

tasks.named("preBuild").configure {
    dependsOn(generateLauncherIcons)
}
