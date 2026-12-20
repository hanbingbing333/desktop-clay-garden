# Assets

原生版运行所需的 39 张 PNG（plant-0~36、drop、parts）已补齐在本目录，
与 `manifest.json` 中的 SHA-256 和字节数逐一核对一致。

3 个 WAV 音效（tap、land、sand）暂未随仓库发布，设计说明见根目录 `AudioDesign.md`；
缺音效不影响构建与运行（无声），补齐后放入本目录即可。

在本目录齐备后，仓库根目录运行 `bash build.sh` 即可构建 macOS App。
