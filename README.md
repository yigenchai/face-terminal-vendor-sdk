# face-terminal-vendor-sdk

Public static Maven repository hosting third-party Android vendor SDKs and offline face recognition models used by Betly Face Terminal (`apps/face-terminal`).

## Gradle Usage

Add the `maven` branch repository in `settings.gradle`:

```groovy
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
        maven { url "https://raw.githubusercontent.com/yigenchai/face-terminal-vendor-sdk/maven" }
    }
}
```

Add dependencies in `app/build.gradle`:

```groovy
dependencies {
    baiduNpuImplementation "com.betly.vendor:baidu-face-npu:3.2-20260528"
    baiduNpuImplementation "com.betly.vendor:baidu-face-npu-models:3.2-20260528"

    baiduStandardImplementation "com.betly.vendor:baidu-face-standard:8.6-20251124"
    baiduStandardImplementation "com.betly.vendor:baidu-face-standard-models:8.6-20251124"

    implementation "com.betly.vendor:ynh-api:20251224"
}
```

## Published Artifacts

| Coordinate | Packaging | Source |
| :--- | :--- | :--- |
| `com.betly.vendor:baidu-face-npu:3.2-20260528` | `aar` | `Baidu_Face_Offline_SDK_Android_356x_NPU_3.2/lib/facelibrary-release-3568-20260528.aar` |
| `com.betly.vendor:baidu-face-npu-models:3.2-20260528` | `aar` | `Baidu_Face_Offline_SDK_Android_356x_NPU_3.2/lib/face-sdk-models/` packaged under `assets/face-sdk-models/` |
| `com.betly.vendor:baidu-face-standard:8.6-20251124` | `aar` | `Baidu_Face_Offline_SDK_Android_8.6/sdk/facelibrary-release-8.5-composite-20251124.aar` |
| `com.betly.vendor:baidu-face-standard-models:8.6-20251124` | `aar` | `Baidu_Face_Offline_SDK_Android_8.6/sdk/assets/face-sdk-models/` packaged under `assets/face-sdk-models/` |
| `com.betly.vendor:ynh-api:20251224` | `jar` | `YNH-API/YNHAPI-20251224.jar` |

## Publishing / Updating Artifacts

Do **not** enable Git LFS on the `maven` branch (`raw.githubusercontent.com` serves LFS pointer text instead of binary content). Every published file must remain under GitHub's 100 MB single-file limit.

```bash
./scripts/publish-maven.sh --docs-dir /path/to/betly/apps/face-terminal/docs --push
```
