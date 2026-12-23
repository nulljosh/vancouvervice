#!/bin/sh
# Commits the Unreal project on the drive to its own git repo there, with the big binary files in Git LFS.
# Run with the editor closed, so no asset is half saved.  sh unreal/commit.sh ["message"]
# Local only: it adds no remote and never pushes. The saved level holds the Cesium token, so never push it to a public repo.
set -eu
. "$(cd "$(dirname "$0")" && pwd)/drive.sh"

if pgrep -x UnrealEditor >/dev/null; then echo "refusing to commit: UnrealEditor is running. Save and close it first." >&2; exit 1; fi
git lfs version >/dev/null 2>&1 || { echo "Git LFS is missing. Install it with: brew install git-lfs" >&2; exit 1; }
[ -f "$VV_PROJECT" ] || { echo "project not found at $VV_PROJECT" >&2; exit 1; }

cd "$(dirname "$VV_PROJECT")"
[ -e .git ] || git init -q
git lfs install --local >/dev/null

# Both files are written once; edit them in the project after that.
[ -f .gitattributes ] || cat > .gitattributes <<'EOF'
*.uasset filter=lfs diff=lfs merge=lfs -text
*.umap filter=lfs diff=lfs merge=lfs -text
*.fbx filter=lfs diff=lfs merge=lfs -text
*.glb filter=lfs diff=lfs merge=lfs -text
*.png filter=lfs diff=lfs merge=lfs -text
*.jpg filter=lfs diff=lfs merge=lfs -text
*.wav filter=lfs diff=lfs merge=lfs -text
*.mp3 filter=lfs diff=lfs merge=lfs -text
*.ttf filter=lfs diff=lfs merge=lfs -text
EOF
# Everything here is rebuilt by the editor or package.sh. ._* files are what macOS leaves on exFAT drives.
[ -f .gitignore ] || cat > .gitignore <<'EOF'
/Binaries/
/DerivedDataCache/
/Intermediate/
/Saved/
/Plugins/**/Intermediate/
/*.xcworkspace
__pycache__/
.env
.DS_Store
._*
EOF

git add -A
if git diff --cached --quiet; then echo "nothing new to commit"; exit 0; fi
git commit -q -m "${1:-Unreal project $(date +%Y-%m-%d)}"
echo "committed $(git rev-parse --short HEAD) in $PWD, $(git lfs ls-files | wc -l | tr -d ' ') files in Git LFS"
