"""
Packages build/web/ into assets/web_client/web_bundle.zip for embedding inside the native APK,
and also copies the standalone web build to Builds/Web/.
"""
import os
import shutil
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD_WEB = os.path.join(ROOT, "build", "web")
ASSET_ZIP = os.path.join(ROOT, "assets", "web_client", "web_bundle.zip")
OUT_WEB = os.path.join(ROOT, "Builds", "Web")


def main():
    if not os.path.exists(os.path.join(BUILD_WEB, "index.html")):
        raise FileNotFoundError(
            f"Missing {BUILD_WEB}/index.html. Run 'flutter build web' first."
        )

    os.makedirs(os.path.dirname(ASSET_ZIP), exist_ok=True)
    # Remove any nested web_bundle.zip copied by flutter build web from assets/web_client/
    for r, _, fs in os.walk(BUILD_WEB):
        for f in fs:
            if f == "web_bundle.zip":
                os.remove(os.path.join(r, f))

    with zipfile.ZipFile(ASSET_ZIP, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        file_count = 0
        for r, _, fs in os.walk(BUILD_WEB):
            for f in fs:
                if f == "web_bundle.zip":
                    continue
                full = os.path.join(r, f)
                rel = os.path.relpath(full, BUILD_WEB).replace("\\", "/")
                zf.write(full, rel)
                file_count += 1

    size_mb = os.path.getsize(ASSET_ZIP) / (1024 * 1024)
    print(f"[bundle_web_client] Packaged {file_count} files -> {ASSET_ZIP} ({size_mb:.2f} MB)")

    if os.path.exists(OUT_WEB):
        shutil.rmtree(OUT_WEB)
    shutil.copytree(BUILD_WEB, OUT_WEB)
    print(f"[bundle_web_client] Copied standalone web build -> {OUT_WEB}")


if __name__ == "__main__":
    main()
