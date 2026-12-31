# moonvorbis

纯 MoonBit 实现的 OGG/Vorbis 音频解码器。不依赖任何 C 库或系统编解码器，
从字节流到 PCM 全部由 MoonBit 代码完成。

支持解码为标准 WAV、命令行批量转换，以及编译成 WebAssembly 在浏览器内直接播放。

项目主页：<https://ll728.github.io/moonvorbis/> —— 在线演示在
<https://ll728.github.io/moonvorbis/demo/>。

## 功能

- **OGG 容器**：页解析、segment table 重组、CRC-32 校验、packet 组装
- **Vorbis 头部**：identification / comment / setup 三个包头
- **Codebook**：Huffman 解码、VQ lookup type 1/2、`sequence_p` 累加、ordered 与 sparse 编码
- **Floor 0**：由 LSP 系数与幅度还原增益曲线
- **Floor 1**：曲线解码与合成
- **Residue**：type 0 / type 1 / type 2，含多声道交错 VQ
- **立体声耦合**：magnitude/angle 反变换
- **IMDCT 与重叠相加**：含长短块（window switching）切换
- **元数据**：comment 头里的 vendor 与 TITLE / ARTIST 等标签，按 key 查询（不区分 ASCII 大小写，支持同名标签重复出现）
- **输出**：多声道 16-bit PCM WAV

## 安装

作为依赖引入：

```bash
moon add LL728/moonvorbis
```

下面的库示例和命令行入口都要读写文件，所以还得加上 `moonbitlang/x`——依赖不会
跟着包传递，只加 `LL728/moonvorbis` 的话 `import "moonbitlang/x/fs"` 会报
「containing module is not imported」。**必须锁版本 0.5.5**：0.5.6 起 `x/fs` 改用了
MoonBit 已移除的 `Int64::to_uint`，装最新版会直接编译失败：

```bash
moon add moonbitlang/x@0.5.5
```

只用 `decode_ogg` 这类纯内存接口（传 `Bytes`、收 `Result`）的话，加
`LL728/moonvorbis` 一条就够，解码库本身不依赖 `moonbitlang/x`。

已发布到 mooncakes.io：<https://mooncakes.io/docs/LL728/moonvorbis>。

在本仓库内开发：

```bash
moon check --target wasm-gc
moon test  --target wasm-gc
```

## 用法

### 作为库使用

引入依赖后（见上文「安装」），解码只需 `decode_ogg` 与 `wav_encode_pcm16` 两步：

```moonbit
// moon.pkg
import {
  "LL728/moonvorbis",
  "moonbitlang/x/fs",
}

options(
  is_main: true,
)

// main.mbt —— 把 in.ogg 解成 16-bit PCM WAV，并打印元数据
fn main {
  try {
    let data = @fs.read_file_to_bytes("in.ogg")
    match @moonvorbis.decode_ogg(data) {
      Ok(stream) => {
        let wav = @moonvorbis.wav_encode_pcm16(
          stream.pcm(),
          stream.sample_rate(),
        )
        @fs.write_bytes_to_file("out.wav", wav)
        println(
          "采样率 \{stream.sample_rate()} Hz，声道 \{stream.channels()}，样本 \{stream.pcm()[0].length()}",
        )
        match stream.metadata() {
          Some(meta) =>
            match meta.get("TITLE") {
              Some(title) => println("标题: \{title}")
              None => ()
            }
          None => ()
        }
      }
      Err(e) => println("解码失败: \{e}")
    }
  } catch {
    @fs.IOError::IOError(msg) => println("I/O 错误: \{msg}")
  }
}
```

`decode_ogg` 一次性解完整文件，返回 `Result[VorbisStream, String]`。需要边收边解时改用流式入口
`VorbisStream::new()`，把 OGG 页逐块喂给 `push_page`，`is_ready()` 为真后即可读 `pcm()`——
两条路径共用同一套解码实现与 granule position 裁剪逻辑。

曲目信息走 `stream.metadata()`，返回 `VorbisComment?`（comment 头解析完成后为 `Some`）。
`get(key)` 取单值，`get_all(key)` 取同名标签的全部取值——规范允许同一个 key 重复出现，
例如多位 ARTIST。key 按规范不区分 ASCII 大小写，`"title"` 与 `"TITLE"` 等价；取不到时
`get` 返回 `None`，`get_all` 返回空数组。

### 命令行

包内自带一份 `demo/sample.ogg`，clone 后可直接跑通：

```bash
moon run cmd/main --target wasm-gc -- demo/sample.ogg out.wav
```

省略输出路径时写入 `input.ogg.wav`。文件里若有 TITLE / ARTIST / ALBUM 标签，
会一并打印出来（`demo/sample.ogg` 没有标签，所以上面这条命令只输出采样率与声道）。

### 浏览器

![浏览器内解码演示](demo/demo.gif)

线上版本：<https://ll728.github.io/moonvorbis/demo/>

这段动画取自 `demo/record.html` 的完整流程：加载 wasm、选中 `demo/sample.ogg`、
解码、画出波形。波形与元信息都来自真实解码结果，不存在预置画面；页面按
`?t=<毫秒>` 渲染流程中的某一刻，`tools/make_demo_gif.py` 逐帧截图再合成 GIF，
所以重新生成的结果是稳定可复现的：

```bash
python -m http.server 8000      # 先在仓库根目录起服务
python tools/make_demo_gif.py
```

本地运行：

```bash
# 重新生成 demo/moonvorbis.wasm（仓库内已附带一份）
moon build --target wasm-gc --release
cp _build/wasm-gc/release/build/moonvorbis.wasm demo/
python tools/add_notice_section.py demo/moonvorbis.wasm

python -m http.server
# 打开 http://localhost:8000/demo/
```

页面在本地完成解码，音频不会上传。需要浏览器支持 WebAssembly JS String
Builtins：Chrome / Edge 130+、Firefox 134+，Safari 目前不支持。

## 结构

| 文件 | 职责 |
| --- | --- |
| `bitreader.mbt` | LSB-first 位读取器，带越界检查 |
| `ogg_crc.mbt` | OGG 页校验用的 CRC-32 |
| `ogg_page.mbt` | 页头解析与校验 |
| `ogg_packet.mbt` | 跨页 packet 组装 |
| `vorbis_info.mbt` | identification 头 |
| `vorbis_comment.mbt` | comment 头解析与元数据查询（`get` / `get_all`） |
| `vorbis_setup.mbt` | setup 头，聚合下列子结构 |
| `codebook.mbt` | codebook 与 Huffman/VQ 解码 |
| `huffman.mbt` | Huffman 表构建 |
| `floor0.mbt` | floor0 解码与合成 |
| `floor1.mbt` | floor1 解码与合成 |
| `residue.mbt` | residue 配置与解码 |
| `mapping.mbt` | channel mapping 与耦合 |
| `mode.mbt` | block flag / mapping 选择 |
| `mdct.mbt` | IMDCT |
| `window.mbt` | 窗函数 |
| `decoder.mbt` | 解码主循环 |
| `vorbis_stream.mbt` | 高层编排：字节流 → PCM |
| `wav.mbt` | WAV 序列化 |
| `wasm_api.mbt` | WASM 导出接口 |
| `cmd/main/` | 命令行入口 |
| `CHANGELOG.md` | 各版本的改动记录 |
| `index.html` | 项目主页（GitHub Pages 的根路径） |
| `tools/verify.py` | 对 libvorbis 的交叉验证脚本 |
| `tools/vorbisgen.py` | 按规范直接拼出 OGG/Vorbis 测试流 |
| `tools/granule_sweep.py` | 扫 granule position 裁剪行为 |
| `tools/residue_sweep.py` | 扫 residue 各条通路 |
| `tools/floor0_sweep.py` | 扫 floor 0 各条通路 |
| `tools/real_corpus.py` | 多声道/静音声道真实语料与 libvorbis 逐声道对拍 |
| `tools/wasm_contract.py` | 静态校验 wasm 的导入/导出契约 |
| `tools/wasm_smoke.mjs` | 在 Node 里跑通 wasm 解码并与命令行产物比对 |
| `tools/make_demo_gif.py` | 逐帧截图并合成演示 GIF |
| `demo/headless-test.html` | 无头浏览器冒烟测试 |
| `demo/decoder.js` | 浏览器侧解码胶水，两个演示页共用 |
| `demo/record.html` | 演示录制页，按 `?t=` 渲染流程中的某一刻 |

## 测试

```bash
moon test --target wasm-gc    # 92 个用例
moon test --target js         # 同一套用例，js 后端
```

解码逻辑只用后端无关的 MoonBit 特性，两个后端跑的是同一套用例，CI 上都会跑。
默认目标是 wasm-gc（`moon.mod` 的 `preferred_target`），浏览器演示用的也是它。

单元测试验证的是「实现与理解自洽」，抓不到规范理解本身的偏差。作为补充，
`tools/verify.py` 从零生成已知内容的 OGG、用本解码器解出 WAV，再和 libvorbis
的输出比较相关系数与 RMS 误差：

```bash
python tools/verify.py --stereo            # 相关系数 0.9999
python tools/verify.py --stereo --noise    # 相关系数 0.9970
```

它也可以直接拿现成的 OGG 文件来验（参考值取自 libsndfile），并会比对帧数——
自造素材和解码器出自同一份理解，帧数这类差异只有真实文件才逼得出来：

```bash
python tools/verify.py song.ogg
```

多声道与静音声道的系统性覆盖走 `tools/real_corpus.py`：用 libvorbis 编出
1/2/3/4/6/8 声道的正弦、噪声、混合素材与「某一声道静音」的素材，逐声道对拍。
静音声道专门盯住一条历史缺陷——floor 未使用的声道在非交错 residue 路径里
必须连 classbook 码字一起跳过，只跳 VQ 会让位流超前、最终读穿 packet：

```bash
python tools/real_corpus.py     # 56 个用例，约十分钟
```

需要 `numpy` 与 `soundfile`。

真实文件覆盖不到的分支得自己造素材。`tools/vorbisgen.py` 按规范直接拼
比特流，造出的流同时交给本解码器和 libvorbis，两边一致才算读对：

```bash
python tools/granule_sweep.py    # 12 组 packet 数 × 尾部裁剪量
python tools/residue_sweep.py    # residue type 0/1 × 单/多声道 × sequence_p
python tools/floor0_sweep.py     # floor 0 的奇/偶阶 × 单/多声道 × 采样率与 Bark 频带数
```

libvorbis 自 1.0 起只用 floor 1 与 residue type 1/2，官方也没有覆盖全部规范的
测试向量，这几个脚本补的就是这部分。`sequence_p` 更绕一层：stb_vorbis 与
libvorbis 对它的语义说法不一致，而 stb 那条路径同样没被真实文件走过——
按 libvorbis 实现后 6 组用例相关系数均为 1.000000。

floor 0 连 stb_vorbis 都直接拒收（`VORBIS_feature_not_supported`），libvorbis
则只在 pre-1.0 的 beta 版里用过它。除了奇数阶与偶数阶要走包络多项式的两个
分支，它还有一处容易读错的地方：**floor 0 没有「floor 已用」标志位**，幅度字段
本身兼作标志，读出 0 就是本帧没有 floor 数据。9 组用例的相关系数均为 1.000000。

WASM 侧另有两个检查，都跑在 CI 上（见 `.github/workflows/ci.yml`）。
`tools/wasm_contract.py` 静态解析二进制，确认导出 `decode_ogg_base64` 的签名是
`String -> String`，且除引擎内置外没有任何导入（`demo/main.js` 用的是空 imports
对象，多一条导入实例化就会失败）。`tools/wasm_smoke.mjs` 在 Node 里真正跑一遍
解码，再拿产物和命令行解码的输出逐字节比对：

```bash
python tools/wasm_contract.py
node tools/wasm_smoke.mjs out.wav
moon run cmd/main --target wasm-gc -- demo/sample.ogg cli.wav
cmp out.wav cli.wav
```

`wasm_smoke.mjs` 需要支持 WebAssembly JS String Builtins 的 Node（22 及以上）。
CI 里还会用刚构建出的 wasm 跑一遍、和仓库内 `demo/moonvorbis.wasm` 的产物比对，
防止 Pages 演示加载的那份产物落后于源码。`demo/headless-test.html` 是同一件事的
浏览器版本，把 WAV 校验和写进页面，可在浏览器里人工复核：

```bash
python -m http.server 8000
# 打开 http://localhost:8000/demo/headless-test.html
```

随附的 `demo/sample.ogg` 解出 2ch / 44100Hz / 44100 帧；Node 与命令行两条路径
的产物逐字节相同。

## 开发记录

[当 52 个测试全绿，却解不出一段正弦波](docs/stb-vorbis-cross-validation.md) ——
记录用 stb_vorbis 交叉验证揪出 7 处 Vorbis 规范偏差的过程，以及为什么自造测试
抓不到这类错误。

## 限制

### 运行环境

| 项 | 要求 |
| --- | --- |
| MoonBit | 本地实测 0.1.20261104；CI 装最新版。`moon.mod` 依赖 `moonbitlang/x@0.5.5` |
| 后端 | `wasm-gc`（`preferred_target`）与 `js` 均实测通过；`native` 需自备 C 工具链，CI 覆盖 |
| 浏览器 | 需 WebAssembly JS String Builtins：Chrome / Edge 130+、Firefox 134+；Safari 不支持 |
| Python（仅验证脚本） | 3.10+，需 `numpy` 与 `soundfile` |

### 输入范围

- **只做解码**，不做编码，不做 Ogg 串联（多逻辑流）拼接；遇到第二个逻辑流按单流处理：解码到第一个流的 EOS 即停止，其后的逻辑流整段忽略（`VorbisStream` 用 `FLAG_BOS` / serial 识别新流）。
- **无输入规模上限，但 PCM 全量驻留内存**：`decode_ogg` 与逐页喂入的 `VorbisStream::push_page` 都把解出的样本累积在流对象里，每声道每帧 4 字节（Float），44.1 kHz 单声道约 176 KB/秒、立体声约 352 KB/秒、6 声道约 1 MB/秒，1 分钟 44.1 kHz 立体声约 20 MB。`push_page` 只省掉「整文件读入内存」，不降低 PCM 占用；当前没有取走并清空已解样本的接口，长音频请按段自行切分文件解码。
- **不支持的输入**一律返回 `Result` 的 `Err`（含具体原因字符串），不 panic、不静默跳过：截断的页、CRC 不符、非法 codebook 码长、residue/floor/mapping 类型越界、packet 位流读穿等。
- 未实现的规范特性：Ogg chained streams 的完整播放（只解第一个逻辑流）、非 Vorbis 的 Ogg 内容、Vorbis I 之外的 profile。

## 参考与许可

本项目为原创实现，按 [Vorbis I specification](https://xiph.org/vorbis/doc/Vorbis_I_spec.html)
（Xiph.Org Foundation）从零开发，未移植任何上游代码，仓库内不含上游源文件。
本项目采用 [Apache-2.0](LICENSE) 许可证。

开发过程中参考了以下开源项目，仅作为规范的独立读法参照与输出对照，
其源码未并入本项目：

| 项目 | 链接 | 许可证 | 参考范围 |
| --- | --- | --- | --- |
| stb_vorbis | <https://github.com/nothings/stb/blob/master/stb_vorbis.c> | public domain | 作为同一份规范的确定性读法，用于定位 7 处规范理解偏差 |
| libvorbis | <https://github.com/xiph/vorbis> | BSD-3-Clause | floor 0 合成公式的期望值推算；`sequence_p` 语义歧义时以其为准；工具脚本的输出对照参考实现 |

`tools/` 下的验证脚本调用 libvorbis（经 Python soundfile / libsndfile）作为对照实现，
不复制其代码。

依赖只有下面两条，都是 Apache-2.0，与本项目许可证一致：

| 依赖 | 链接 | 许可证 | 用途 |
| --- | --- | --- | --- |
| moonbitlang/core | <https://github.com/moonbitlang/core> | Apache-2.0 | 缓冲区、base64、UTF-8 解码与数学函数；随 MoonBit 工具链提供 |
| moonbitlang/x | <https://github.com/moonbitlang/x> | Apache-2.0 | 只有命令行入口用到（`moonbitlang/x/fs`）；解码库本身不依赖 |

### 二进制分发：必须随附第三方声明

`demo/moonvorbis.wasm` 是**二进制再分发物**。它静态链接了 core 的 `@math.exp`、
`@math.atan`、`@math.cos`、`@math.sinf`/`cosf` 与 `@math.scalbnf`，调用点在
`floor0.mbt`、`window.mbt`、`mdct.mbt`、`codebook.mbt`；而 core 的 `exp`、
`scalbn`、`hypot` 源自 **fdlibm**（Sun Microsystems，经 V8 / FreeBSD 转写）。
fdlibm 的许可条件是「notice is preserved」，V8 的 BSD-3-Clause 要求二进制分发
在文档中复现版权声明与免责声明。

**只在上面写「依赖是 Apache-2.0」不足以履行这个义务**：core 整体虽是 Apache-2.0，
但其中部分源文件是 fdlibm 衍生物，它们随 wasm 一起被静态链接、被再分发；义务跟着
被链接的代码走，不因为它属于「外部依赖」而消失。

因此：

- **仓库根目录 [NOTICE](NOTICE) 原样复现了 `moonbitlang/core` 的 NOTICE 全文**
  （固定来源 commit `a17e86dcb672278329f5aac2f86e8605448de1de`），含首段
  IDEA 机构归属与 fdlibm / V8 / musl / FreeBSD 等全部归属声明；
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 给出逐项说明与许可全文，并收录
  同一份 NOTICE 原文；`demo/` 目录下另放有逐字节一致的 `demo/NOTICE`、
  `demo/THIRD_PARTY_NOTICES.md`，与 `demo/moonvorbis.wasm` 同目录随附。
  分发 wasm 时必须一并提供这些声明；
- wasm 二进制末尾附有名为 `third_party_notices` 的 WebAssembly 自定义段，
  **内嵌 NOTICE 全文**（不是仅指向外部文件的指针），可用
  `python tools/add_notice_section.py --verify demo/moonvorbis.wasm` 复核；
- 重新构建 wasm 后必须执行一次
  `python tools/add_notice_section.py demo/moonvorbis.wasm`
  注入该段，CI 会校验（见 `.github/workflows/ci.yml`）。

核对方法（评审可自行复现）：对 wasm 做静态字节扫描，可检出 `e_exp.c` 的
`invln2`（0x3ff71547652b82fe）、P1–P5 系数，以及 `e_hypot.c` 的掩码
0x7fe0000000000000。

仓库内的测试素材与产物均为本项目自行生成，不含任何第三方素材：

| 文件 | 来源 |
| --- | --- |
| `demo/sample.ogg` | 按 `tools/verify.py` 的信号规格生成：左声道 440 Hz、右声道 554 Hz 的立体声正弦波，44.1 kHz、1 秒，无第三方内容 |
| `demo/moonvorbis.wasm` | 由本仓库源码构建（`moon build --target wasm-gc --release`） |
| `demo/demo.gif` | 由 `tools/make_demo_gif.py` 对 `demo/record.html` 逐帧截图合成，波形取自真实解码结果 |

`tools/vorbisgen.py` 及各 sweep 脚本直接按 Vorbis I 规范拼接比特流，所生成的测试流
不派生于任何现有素材。
