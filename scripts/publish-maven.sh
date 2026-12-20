#!/usr/bin/env bash
set -euo pipefail

GROUP_ID="com.betly.vendor"
GROUP_PATH="${GROUP_ID//.//}"

NPU_VERSION="3.2-20260528"
STANDARD_VERSION="8.6-20251124"
YNH_VERSION="20251224"

DOCS_DIR=""
PUSH=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --docs-dir)
      DOCS_DIR="$2"
      shift 2
      ;;
    --push)
      PUSH=true
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: $0 --docs-dir <path-to-face-terminal-docs> [--push]" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$DOCS_DIR" ]]; then
  echo "Error: --docs-dir is required" >&2
  exit 1
fi

DOCS_DIR="$(cd "$DOCS_DIR" && pwd)"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

NPU_AAR_SRC="$DOCS_DIR/Baidu_Face_Offline_SDK_Android_356x_NPU_3.2/lib/facelibrary-release-3568-20260528.aar"
NPU_MODELS_SRC="$DOCS_DIR/Baidu_Face_Offline_SDK_Android_356x_NPU_3.2/lib/face-sdk-models"
STD_AAR_SRC="$DOCS_DIR/Baidu_Face_Offline_SDK_Android_8.6/sdk/facelibrary-release-8.5-composite-20251124.aar"
STD_MODELS_SRC="$DOCS_DIR/Baidu_Face_Offline_SDK_Android_8.6/sdk/assets/face-sdk-models"
YNH_JAR_SRC="$DOCS_DIR/YNH-API/YNHAPI-20251224.jar"

for p in "$NPU_AAR_SRC" "$NPU_MODELS_SRC" "$STD_AAR_SRC" "$STD_MODELS_SRC" "$YNH_JAR_SRC"; do
  if [[ ! -e "$p" ]]; then
    echo "Error: missing source path: $p" >&2
    exit 1
  fi
done

md5_hex() {
  if command -v md5 >/dev/null 2>&1; then
    md5 -q "$1"
  else
    md5sum "$1" | awk '{print $1}'
  fi
}

sha1_hex() {
  shasum -a 1 "$1" | awk '{print $1}'
}

sha256_hex() {
  shasum -a 256 "$1" | awk '{print $1}'
}

write_checksums() {
  local file="$1"
  md5_hex "$file" > "${file}.md5"
  sha1_hex "$file" > "${file}.sha1"
  sha256_hex "$file" > "${file}.sha256"
}

build_assets_aar() {
  local pkg_name="$1"
  local models_dir="$2"
  local out_aar="$3"
  local stage_dir
  stage_dir="$(mktemp -d)"

  cat > "$stage_dir/AndroidManifest.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="${pkg_name}" />
EOF

  mkdir -p "$stage_dir/jar-empty/META-INF"
  printf 'Manifest-Version: 1.0\n' > "$stage_dir/jar-empty/META-INF/MANIFEST.MF"
  (cd "$stage_dir/jar-empty" && zip -q -r "$stage_dir/classes.jar" META-INF)
  rm -rf "$stage_dir/jar-empty"

  : > "$stage_dir/R.txt"

  mkdir -p "$stage_dir/assets/face-sdk-models"
  rsync -a --exclude='.DS_Store' "$models_dir/" "$stage_dir/assets/face-sdk-models/"

  rm -f "$out_aar"
  (cd "$stage_dir" && zip -q -r "$out_aar" AndroidManifest.xml classes.jar R.txt assets)
  rm -rf "$stage_dir"
}

publish_artifact() {
  local repo_dir="$1"
  local artifact_id="$2"
  local version="$3"
  local packaging="$4"
  local src_file="$5"

  local artifact_root="$repo_dir/$GROUP_PATH/$artifact_id"
  local version_dir="$artifact_root/$version"
  mkdir -p "$version_dir"

  local target_file="$version_dir/${artifact_id}-${version}.${packaging}"
  cp "$src_file" "$target_file"
  write_checksums "$target_file"

  local pom_file="$version_dir/${artifact_id}-${version}.pom"
  cat > "$pom_file" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
  <modelVersion>4.0.0</modelVersion>
  <groupId>${GROUP_ID}</groupId>
  <artifactId>${artifact_id}</artifactId>
  <version>${version}</version>
  <packaging>${packaging}</packaging>
</project>
EOF
  write_checksums "$pom_file"

  local last_updated
  last_updated="$(date -u +%Y%m%d%H%M%S)"
  local versions_xml=""
  for dir in "$artifact_root"/*/; do
    [[ -d "$dir" ]] || continue
    local v
    v="$(basename "$dir")"
    versions_xml+="      <version>${v}</version>"$'\n'
  done

  local metadata_file="$artifact_root/maven-metadata.xml"
  cat > "$metadata_file" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<metadata>
  <groupId>${GROUP_ID}</groupId>
  <artifactId>${artifact_id}</artifactId>
  <versioning>
    <latest>${version}</latest>
    <release>${version}</release>
    <versions>
${versions_xml}    </versions>
    <lastUpdated>${last_updated}</lastUpdated>
  </versioning>
</metadata>
EOF
  write_checksums "$metadata_file"
}

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "Packaging pure-assets AARs..."
NPU_MODELS_AAR="$WORK_DIR/baidu-face-npu-models-${NPU_VERSION}.aar"
STD_MODELS_AAR="$WORK_DIR/baidu-face-standard-models-${STANDARD_VERSION}.aar"

build_assets_aar "com.betly.vendor.baidu.npu.models" "$NPU_MODELS_SRC" "$NPU_MODELS_AAR"
build_assets_aar "com.betly.vendor.baidu.standard.models" "$STD_MODELS_SRC" "$STD_MODELS_AAR"

MAVEN_STAGE="$WORK_DIR/maven-repo"
mkdir -p "$MAVEN_STAGE"

echo "Generating Maven repository layout..."
publish_artifact "$MAVEN_STAGE" "baidu-face-npu" "$NPU_VERSION" "aar" "$NPU_AAR_SRC"
publish_artifact "$MAVEN_STAGE" "baidu-face-npu-models" "$NPU_VERSION" "aar" "$NPU_MODELS_AAR"
publish_artifact "$MAVEN_STAGE" "baidu-face-standard" "$STANDARD_VERSION" "aar" "$STD_AAR_SRC"
publish_artifact "$MAVEN_STAGE" "baidu-face-standard-models" "$STANDARD_VERSION" "aar" "$STD_MODELS_AAR"
publish_artifact "$MAVEN_STAGE" "ynh-api" "$YNH_VERSION" "jar" "$YNH_JAR_SRC"

echo "Checking file sizes (< 100 MB GitHub hard limit)..."
MAX_BYTES=$((100 * 1024 * 1024))
while IFS= read -r -d '' f; do
  size=$(wc -c < "$f" | tr -d ' ')
  if (( size >= MAX_BYTES )); then
    echo "Error: file exceeds 100 MB GitHub limit: $f ($size bytes)" >&2
    exit 1
  fi
done < <(find "$MAVEN_STAGE" -type f -print0)

echo "Artifact sizes:"
find "$MAVEN_STAGE" -type f \( -name '*.aar' -o -name '*.jar' \) -exec ls -lh {} +

echo "Updating orphan 'maven' branch..."
cd "$REPO_ROOT"
MAVEN_WT="$WORK_DIR/maven-wt"
if git show-ref --verify --quiet refs/heads/maven || git ls-remote --exit-code --heads origin maven >/dev/null 2>&1; then
  git fetch origin maven:maven >/dev/null 2>&1 || true
  git worktree add "$MAVEN_WT" maven
else
  git worktree add --detach "$MAVEN_WT"
  (
    cd "$MAVEN_WT"
    git checkout --orphan maven
    git rm -rf . >/dev/null 2>&1 || true
  )
fi

rsync -a --exclude='.git' "$MAVEN_STAGE/" "$MAVEN_WT/"

(
  cd "$MAVEN_WT"
  git add -A
  if git diff --cached --quiet; then
    echo "No changes on maven branch."
  else
    git commit -m "chore: publish face-terminal vendor SDKs (npu ${NPU_VERSION}, standard ${STANDARD_VERSION}, ynh ${YNH_VERSION})"
  fi
  if [[ "$PUSH" == "true" ]]; then
    git push -u origin maven
  fi
)

git worktree remove --force "$MAVEN_WT"
echo "Done."
