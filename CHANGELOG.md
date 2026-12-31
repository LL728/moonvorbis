# 更新日志

本项目遵循[语义化版本](https://semver.org/lang/zh-CN/)。版本号与日期以
[mooncakes.io](https://mooncakes.io/docs/LL728/moonvorbis) 上的发布记录为准。

## [0.1.12] - 2027-01-01

### 修复

- **第三方声明完整履行上游 NOTICE 随附义务（Apache-2.0 §4(d)）**。在 0.1.10 补齐
  core NOTICE 首段 IDEA 机构归属之后，进一步把 `moonbitlang/core` 在
  commit `a17e86dcb672278329f5aac2f86e8605448de1de` 的 NOTICE **全文**原样引入
  仓库根目录 `NOTICE`，`THIRD_PARTY_NOTICES.md` 同步收录全文并说明各载体；
  `demo/` 目录放置逐字节一致的 `demo/NOTICE`、`demo/THIRD_PARTY_NOTICES.md`，
  演示页与网站页脚直接链接。
- `tools/add_notice_section.py` 改为在 `demo/moonvorbis.wasm` 的
  `third_party_notices` 自定义段内**内嵌 NOTICE 全文**（含 IDEA 归属及 fdlibm /
  V8 / Go / musl / Arm / FreeBSD / Orson Peters 全部段落），不再只放指向外部文件的
  摘要；`--verify` 逐字校验内嵌内容与根目录 `NOTICE` 一致。重新注入 wasm，
  解码行为不变（`demo/sample.ogg` 输出 SHA-256 仍为 `8aee7414…605ae`）。
- CI 的「第三方声明随附义务」步骤增加 NOTICE 全文关键字、demo 副本 `cmp`
  以及 wasm 内嵌全文校验，防止任一载体回退。
- **适配新版 moon 工具链（0.1.20261218）**：`link.wasm-gc.exports` 已被弃用，
  根包改为 `pkgtype(kind: "foreign_library")` 并在 `decode_ogg_base64` 上使用
  `#export_name("decode_ogg_base64")`；`VorbisStream` 改用不透明类型声明
  （去掉 `pub`/`priv` 修饰），`moon info` 生成的接口快照同步更新；按新版工具链
  重新构建 `demo/moonvorbis.wasm` 并注入完整 NOTICE 段（76255 字节）。
  `moon fmt --check`、`moon check --target wasm-gc --deny-warn` 通过，
  wasm-gc 与 js 均 92/92，`demo/sample.ogg` 解码结果 SHA-256 不变。

## [0.1.11] - 2026-12-08

### 修复

- **`moon.pkg` 未声明包类型，新版 moon 拒绝检查**。2026-12-08 的 CI 安装最新版
  工具链后在 `moon check` 阶段报 `Package manifest moon.pkg configures link
  without declaring pkgtype`。本包是被依赖的库（同时导出 wasm 入口），补
  `pkgtype(kind: "library")`。0.1.10 的包内仍是旧清单，故单独发一版保证注册表
  产物与仓库一致；wasm 字节与 0.1.10 完全相同。

## [0.1.10] - 2026-12-08

### 修复

- **第三方声明遗漏 core NOTICE 首段的机构归属**。`moonbitlang/core` 的 NOTICE 第 1–2 行
  载明 “This product includes software developed at International Digital Economy
  Academy (https://www.idea.edu.cn/).”，此前 `THIRD_PARTY_NOTICES.md` 与 wasm 内的
  `third_party_notices` 段只复现了该文件第 4 行起的 fdlibm / V8 段落，把首段当作
  core 自身署名跳过。Apache-2.0 §4(d) 要求 Derivative Works 随附 NOTICE 中的**全部**
  归属声明，不得挑选，故补齐：
  - `THIRD_PARTY_NOTICES.md` 在「1. MoonBit 标准库 moonbitlang/core」下新增
    「1.1 机构归属」，原文照录该两行并说明适用依据；原 fdlibm / 其他归属顺延为
    1.2 / 1.3。
  - `tools/add_notice_section.py` 的 `NOTICE` 常量在首句后追加同样两行，注入段从
    527 字节增至约 640 字节；`--verify` 增加 `International Digital Economy
    Academy` 与 `idea.edu.cn` 两项检查。
  - CI 的「第三方声明随附义务」步骤增加三条断言（文档两处、脚本一处），防止归属
    再次被静默删除。
- 重建 `demo/moonvorbis.wasm` 并重注入声明段。本次为零代码改动：`demo/sample.ogg`
  解码输出的 SHA-256 仍为 `8aee7414…605ae`、176444 字节。

## [0.1.9] - 2026-12-06

### 修复

- **codebook `dimensions` 为 0 时解析期死循环（DoS）**。`Codebook::parse` 读完
  16 位 `dimensions` 后未校验非零，而 lookup type 1 会调用
  `lookup1_values(entries, dim)`；`dim = 0` 时 `pow_int(x, 0)` 恒为 1，循环条件
  永真。floor0 / residue 的 `dimensions is zero` 守卫在解码阶段才执行，来不及。
  现在解析期直接返回 `codebook dimensions is zero`；`lookup1_values` 另加
  `dim <= 0 || entries <= 0` 兜底，并改用提前退出的 Int64 乘法（`pow_le`）判断
  幂次，避免 Int32 溢出导致的误判与超长迭代。实测：把 `demo/sample.ogg` 中
  lookup type 1 的码本（offset 1672，dim=8/entries=6561）改成 dim=0 并重算全部
  页 CRC，修复前 45 秒仍未退出（强杀），修复后 0.26 秒返回 Err。
- **chained Ogg（多逻辑流拼接）解码失败**。`VorbisStream::push_page` 在三个 header
  解析完后把所有 packet 无条件交给 `decode_packet`，而第二个逻辑流的 BOS 页带来新的
  identification header（packet type 位非 0），整个文件因此报 `not an audio packet`。
  现在按 README「遇到第二个逻辑流按单流处理」的既有约定，只解第一个逻辑流：serial
  变化、或 header 已就绪后又出现 `FLAG_BOS` 页，即标记结束并忽略其后所有页（也不参与
  granule 统计）。把两个合法文件首尾相接，解码结果与单流逐字节相同
  （WAV SHA-256 `8aee7414…605ae`）。
- **floor0 `amplitude_bits` 未校验上界会 panic**。该字段占 6 位（最大 63），
  此前直接传给 `BitReader::read_bits`，> 32 时命中位宽断言抛异常，违反「非法输入
  返回 Err、不 panic」的约定。现在 `Floor0::parse` 对 > 32 返回
  `floor0 amplitude_bits too large`。

### 测试

- 新增「串联两个逻辑流只解第一个」用例；新增 `wasm_api_wbtest.mbt`（合法输入产出
  WAV、非法 base64 / 非 OGG 返回空串）；新增 floor0 `amplitude_bits` 越界用例；
  `bitreader.mbt` 的用例从 `moonvorbis_wbtest.mbt` 迁到独立的
  `bitreader_wbtest.mbt`；`vorbis_stream_wbtest.mbt` 补两条新逻辑流检测用例；
  `codebook_wbtest.mbt` 补 dimensions 为 0 的用例；新增「串联 serial 不同的两个
  逻辑流只解第一个」端到端用例（此前 serial 分支只有单元测试覆盖，端到端只覆盖
  同 serial 拼接）。用例 84 → 92。

### 行为变更

- **codebook `dimensions = 0` 现在在解析期就返回 `Err`**。此前只要该码本恰好
  没被解码路径用到，仍能正常解码；现在一律拒绝。这类码本本身违反规范，已知
  编码器不会产生，但若存在依赖它的存量文件，会从「能解码」变为「返回 Err」。

### 文档

- README 输入范围写明 `VorbisStream::push_page` 只解决「分块读入」，PCM 仍全量驻留
  内存（1 分钟 44.1 kHz 立体声约 20 MB），长音频需按段自行切分解码。
- `BitReader::read_bits` 注明 `n` 越界是调用方编程契约（`guard!`），数据耗尽不 panic。

### 构建

- 重建 `demo/moonvorbis.wasm` 并重新注入 `third_party_notices` 段（64224 → 64774 字节）。

## [0.1.8] - 2026-12-06

### 修复

- **位读取越界会抛异常**。`BitReader::read_bit` 在数据耗尽时读越界，抛
  `array element access out of bounds`，与功能规格 F1「越界必须返回错误或 0，
  不能 panic」冲突。现在越界返回 0 且不推进位置，截断包由上层按数据不足处理。
  补两条用例（越界返回 0、`read_bits(32)` 上界）。
- `residue.mbt` 的注释与代码对齐：type 2 的 `actual_size` 是 `n * ch`
  （`n` 为每声道目标长度），不是 `n * 2`。
- 重建 `demo/moonvorbis.wasm` 并重新注入 `third_party_notices` 段。
  解码 `demo/sample.ogg` 的输出与改动前逐字节相同（SHA-256 一致）。

## [0.1.7] - 2026-12-06

### 文档

- 补齐 `THIRD_PARTY_NOTICES.md` 的义务来源清单：补入 `codebook.mbt` 的
  `@math.scalbnf`（core 的 `math/scalbn.mbt` 头部标注源自 FreeBSD `e_powf.c`，
  同为 Sun 版权）与 `floor0.mbt` 的 `@math.cos`，并给出可直接运行的十六进制
  常量扫描脚本；补记注入脚本的幂等性与「注入前后解码输出逐字节相同」的证据。
- README 说明为什么只声明「依赖是 Apache-2.0」不足以履行 fdlibm / V8 的
  二进制声明义务。
- CI 的「第三方声明随附义务」门禁增加 V8 三条款条文与四个调用源文件的断言。
  0.1.6 的包内已带声明段，本版只补文档与门禁，wasm 字节未变。

## [0.1.6] - 2026-12-06

### 修复

- **二进制分发的第三方声明义务缺失**。`demo/moonvorbis.wasm` 静态链接了
  MoonBit core 中源自 fdlibm（Sun Microsystems，经 V8 转写）的 `exp`，
  而全树与 wasm 均未附带该许可要求保留的版权声明。现补齐三处载体：
  - 新增 `THIRD_PARTY_NOTICES.md`，含 fdlibm、V8、MoonBit core 的版权声明与许可全文；
  - `demo/moonvorbis.wasm` 内新增 `third_party_notices` 自定义段，由
    `tools/add_notice_section.py` 注入，可机读复核；
  - CI 新增「第三方声明随附义务」步骤，守住文档与二进制两个载体。
  README 与 `floor0.mbt`/`codebook.mbt` 补来源说明。

## [0.1.5] - 2026-12-02

### 修复

- **EOS 页里的零长度音频 packet 越界崩溃**。有些编码器在收尾页写一个 0 字节的
  音频 packet，`decode_packet` 不判长度就直接读 packet type，读穿缓冲区抛
  `array element access out of bounds`（decoder.mbt）。libvorbis / stb_vorbis
  遇到读不出 packet type 的包直接跳过，现在改为返回空帧。
- **`decode_ogg` 对无完整头部的输入返回 `Ok`**。空字节流、只有半页的截断流、
  非 OGG 内容在三个 header 都没解析完时，原来照样返回一个空的 `VorbisStream`，
  调用方无从判断失败。现在按 README「不支持的输入一律 `Err`」的约定返回
  `Err("no complete Vorbis header")`（vorbis_stream.mbt），并补了三条边界用例。

## [0.1.4] - 2026-10-17

### 修复

- **含静音声道的 3/4/8 声道文件解码崩溃**。非交错 residue 路径里，标记为
  skip 的声道（floor 未使用且无耦合）跳过了 VQ 数据，classbook 码字却照读，
  位流因此超前，最终把 packet 读穿。libvorbis 编码的 silent0/silent1
  3/4/8 声道素材此前全部崩溃，修复后 56 例真实语料 0 异常。
- **32 位码字流越界崩溃**。Huffman 码长数组只开了 32 个位置，32 位码字
  要写到第 33 个。

### 变更

- `Residue::decode` 增加 `skip` 参数（标记不参与本帧解码的声道），
  **公开签名有变化**。

## [0.1.3] - 2026-10-03

### 修复

- README 的安装说明漏了 `moon add moonbitlang/x`：库示例要 `import "moonbitlang/x/fs"`，
  而依赖不会跟着包传递，新建项目照着 README 抄会在 `moon check` 时报
  「containing module is not imported」。已在全新项目里按 README 走通验证。

0.1.2 发布时这份说明还没修，包内的 README 是修复前的快照，0.1.3 是第一个带上正确
安装说明的版本。本次只改文档与版本号，代码与解码路径无变化。

## [0.1.2] - 2026-10-03

### 新增

- `VorbisComment::get(key)` 与 `VorbisComment::get_all(key)`，按 key 查询 comment
  元数据（TITLE / ARTIST 等）。key 不区分 ASCII 大小写；规范允许同一 key 重复出现
  （如多位 ARTIST），`get` 取靠前的那个，`get_all` 按文件顺序取全部。
- `VorbisStream::metadata()`，拿到 comment 头的元数据；comment 头解析前返回 `None`。
- 命令行解码时打印 TITLE / ARTIST / ALBUM（文件里有的才打印）。
- `tools/wasm_smoke.mjs`：在 Node 里真正加载 wasm 跑一遍解码，把产物与命令行解码的
  输出逐字节比对。

### 变更

- **`VorbisStream` 不再暴露任何字段**，读取一律走访问器（`is_ready` / `sample_rate` /
  `channels` / `pcm` / `granule_position` / `metadata`）。0.1.1 里这些字段是 MoonBit
  `pub struct` 的默认可见性带出来的，并非有意设计的 API；字段可写会让外部绕过
  `push_page` 的状态机次序。同时删掉了只写不读的 `setup` 字段。
- CI 增加 WASM 契约检查与运行时冒烟，并增加 js 后端测试（与 wasm-gc 跑同一套用例）。

## [0.1.1] - 2026-09-22

### 变更

- README 补齐安装方式、参考项目的许可证与参考范围声明。
- 仓库根路径做成产品主页，README 改名对齐 mooncakes 的约定。

本次改动只涉及文档与包元数据，解码路径无变化。

## [0.1.0] - 2026-09-20

首个发布版本。完整的 Vorbis I 解码链路：

- OGG 容器：页解析、segment table 重组、CRC-32 校验、跨页 packet 组装
- Vorbis 三个包头：identification / comment / setup
- codebook：Huffman 解码、VQ lookup type 1/2、`sequence_p` 累计、ordered 与 sparse 编码
- floor 0 与 floor 1
- residue type 0 / 1 / 2，含多声道交错 VQ
- 声道映射与立体声耦合反变换
- IMDCT 与重叠相加，含长短块切换
- 按 granule position 裁剪输出
- 对外接口 `decode_ogg` 与 `VorbisStream`，输出 16-bit PCM WAV
- 命令行工具、浏览器 WASM demo、与 libvorbis 的交叉验证脚本

[0.1.4]: https://github.com/LL728/moonvorbis/releases/tag/v0.1.4
[0.1.3]: https://github.com/LL728/moonvorbis/releases/tag/v0.1.3
[0.1.2]: https://github.com/LL728/moonvorbis/releases/tag/v0.1.2
[0.1.1]: https://mooncakes.io/docs/LL728/moonvorbis
[0.1.0]: https://mooncakes.io/docs/LL728/moonvorbis
