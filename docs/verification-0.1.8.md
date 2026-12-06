# moonvorbis 0.1.8 验证记录

- 日期：2026-12-06 22:58–23:30 (Asia/Shanghai)
- 提交：`a9cdcbf`（fix: 位读取越界不再抛异常）
- 已推送：`7fddc17..a9cdcbf  master -> master`
- 已发布：mooncakes `LL728/moonvorbis@0.1.8`（registry 实测 `version=0.1.8 license=Apache-2.0`）
- 上一条记录：`docs/pre-push-verification-2026-12-02.md`（0.1.5，82 用例）

## 1 全部命令与实测输出（本轮）

| 项目 | 命令 | 结果 |
|---|---|---|
| 测试 wasm-gc | `moon test --target wasm-gc` | `Total tests: 84, passed: 84, failed: 0` |
| 测试 js | `moon test --target js` | `Total tests: 84, passed: 84, failed: 0` |
| 格式 | `moon fmt --check` | 通过 |
| 检查 | `moon check --target wasm-gc --deny-warn` | 退出码 0 |
| 发布 | `moon publish` | `Server status: 200 OK`；解包后 `Check passed` |
| wasm 契约 | `python tools/wasm_contract.py` | `契约校验: 通过`，65 条导入全部引擎内建 |
| 通知段 | `python tools/add_notice_section.py --verify demo/moonvorbis.wasm` | OK，527 字节 |

## 2 相关系数复测（本轮实跑，非历史引用）

`tools/verify.py` 需要 `soundfile`，本轮已 `pip install soundfile` 后重跑，三者与历史记录逐位一致：

```
单声道 正弦波  声道0: 相关系数 0.9999  RMS 0.0047  OK
立体声 正弦波  声道0: 0.9999 / RMS 0.0047   声道1: 1.0000 / RMS 0.0041  OK
立体声 噪声    声道0: 0.9970 / RMS 0.0208   声道1: 0.9972 / RMS 0.0210  OK
```

噪声低于正弦波是预期行为：宽带信号激励更多 residue 分区，量化误差累积更多。

## 3 本轮修复的两类问题

### 3.1 代码缺陷（已修，`a9cdcbf`）

`BitReader::read_bit` 原先用 `unsafe_get` 直读，位耗尽时抛
`RuntimeError: array element access out of bounds`，与功能规格 F1 的
「越界返回 0，不能 panic」冲突。现越界返回 0 且**不推进 `pos`**，
截断包由上层 `remaining_bits()` 判为数据不足。补 2 条用例，82 → 84。

### 3.2 规格文档错误（已改，`vorbis-解码器-功能规格.md`）

| 项 | 原表述 | 实际 | 证据 |
|---|---|---|---|
| F4 | 「反射实现」 | **非反射 MSB-first**，初值/结果均 0，不取反 | `ogg_crc.mbt:13-19`（`i << 24` 左移链）、`:40-41`（`(c>>24)^byte`） |
| F13 | 正向耦合公式 `M[i]+=M[j]*mag` | 那是**编码端**；解码端是 §4.3.5 的 **4 分支 if-else + 倒序** | `decoder.mbt:172-173`（倒序）、`:176-193`（四分支） |
| F10 | 「X 按 multiplier 1 与 >1 两条路径」 | **不存在此分支**；X = `[0, 1<<rangebits]` + 每 partition 读 rangebits | `floor1.mbt:128-134`；multiplier 仅在 `:166-167` 决定 range 档位 |
| F1 | `struct BitReader { data, pos }` | 须 `mut pos`，否则无法推进 | `bitreader.mbt:19` |

**F4 的定位依据说明**：RFC 3533 只规定多项式 0x04C11DB7，未规定反射/非反射。此项以实测为准——反射实现会让 `demo/sample.ogg` 每页 CRC 全部失败，非反射全部通过。

## 4 真实语料复测（本轮实跑）

`python tools/real_corpus.py`：**56 例，异常 0 个**（`共 56 个用例，异常 0 个: []`）。

覆盖 5 类素材（sine / noise / mixed / silent0 / silent1）× 6 种声道数（1/2/3/4/6/8）× 2 种采样率（44100/48000）。
逐例帧数与参考实现完全相等，相关系数 0.999–1.000。

多声道样例（silent1，除第 1 声道外全静音，最考验声道映射与 residue 交错）：

```
silent1-6ch-44100  22050/22050帧 6ch  +1.000 +1.000 +1.000 +1.000 +1.000
silent1-8ch-48000  24000/24000帧 8ch  +1.000 +1.000 +1.000 +0.999 +1.000 +1.000
```

## 5 三组 sweep 复测（本轮实跑）

三组全部重跑，用例数与 2026-12-02 记录一致，结论相同。

| 脚本 | 用例数 | 结果 |
|---|---|---|
| `tools/residue_sweep.py` | **14** | 全部通过，corr 1.000000（覆盖 type 0/1/2 × 1ch/2ch × partition 4/8 × dim 2/4 × sequence_p） |
| `tools/floor0_sweep.py` | **9** | 全部通过，corr 1.000000（order 2–5 × 1ch/2ch × 22050/44100Hz × bark 32/64；1 组两边皆静音） |
| `tools/granule_sweep.py` | **12** | 全部通过，帧数与 libvorbis 逐个相等（packets 2/4/7 × trim 0/1/5/17） |

三组用例数由 `grep -c "OK"` 独立统计确认，非从旧记录抄录。

### 说明

- residue sweep 覆盖了**真实文件走不到的分支**：libvorbis 自 1.0 起只用 floor 1 与 residue type 1/2，floor 0 仅 pre-1.0 beta 用过；stb_vorbis 解析到 floor 0 直接返回不支持。这些素材由 `tools/vorbisgen.py` 按规范拼比特流生成，判据是「本实现与 libvorbis 都接受且 PCM 一致」。
- floor0 sweep 中「幅度 0」那一组两边都是静音，相关系数无定义，按「两边皆静音」判定通过，不计入相关系数统计。
