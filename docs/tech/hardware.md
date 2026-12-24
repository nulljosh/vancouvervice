# Hardware

Unreal runs off an external drive because the Mac's internal SSD has about 20 GB free. The engine is 49 GB and the project 16 GB.

## Why boots take 15 minutes

The current drive, a LaCie Rugged USB-C, is a spinning disk. It reads at 125 MB/s (measured 2026-10-01). Every editor launch reads tens of gigabytes off it.

## What to buy

Anything that says NVMe or SSD and 1,000 MB/s or more. 1 TB fits the engine and the game. Plug it into a back USB-C port on the Mac mini M4 (those are the fast Thunderbolt ports).

- Easiest: Samsung T7 Shield 1 TB, about 1,000 MB/s. https://www.amazon.ca/s?k=Samsung+T7+Shield+1TB
- Fastest and often cheapest: a USB4 NVMe enclosure plus a 1 TB NVMe stick, about 3,000 MB/s.
  - Enclosure: https://www.amazon.ca/s?k=USB4+NVMe+enclosure
  - Drive: https://www.amazon.ca/s?k=1TB+NVMe+SSD+WD+SN850X
  - Memory Express: https://www.memoryexpress.com/Search/Products?Search=USB4+NVMe+enclosure

Best Buy had the T7 Shield 2 TB at $779.99 on 2026-10-01. Skip that.

## Moving off the LaCie

The LaCie also holds Ollama models, Movies and Music through symlinks from the Mac. Copy all of it to the new drive and repoint the symlinks before the LaCie goes back. Copy `UE_5.8` whole: the Joshua2 and Retarget assets live in its Templates folder.

`sh unreal/copy_drive.sh /Volumes/<new drive>` copies the whole LaCie onto the new drive, then checks every file against the original by checksum. It only reads the LaCie and deletes nothing. It lists the symlinks on the Mac that still point at the LaCie.

The scripts have no drive path in them. `unreal/drive.sh` finds `UE_5.8/` and `Unreal/` at the top of whatever drive `VV_DRIVE` names, so put this in `~/.zshrc` with the new drive's name:

`export VV_DRIVE="/Volumes/<new drive>"`

If the Mac already has an `unreal/.drive` file, change the path in it too. The file only covers the scripts that source `drive.sh`; `unreal/face_scan.py` and `tools/ue_region.sh` need the export. Then run `sh unreal/open.sh`, and update the `/Volumes/LaCie` paths in `docs/tech/unreal.md`.

Once the project opens from the new drive, close the editor and run `sh unreal/commit.sh "message"`. It needs Git LFS (`brew install git-lfs`). It makes a git repo inside `Unreal/VancouverVice` on the drive and commits the project there, with the big files in Git LFS. Run it again after each working session.

- Leave room: Git LFS keeps a second copy of every big file, so the first commit can take up to another 16 GB.
- It is not a backup. The repo sits on the same drive and nothing is pushed.
- Never push it to a public repo: the saved level holds the Cesium token.
- It does not cover the Joshua2 and Retarget assets, because they live in the engine's Templates folder.
