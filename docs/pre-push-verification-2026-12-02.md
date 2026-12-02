# moonvorbis 推送前验证记录

- 日期：2026-12-02 23:10 (Asia/Shanghai)
- moon 版本：0.1.20261104 (940aa18 2026-11-04)
- 推送前基线 commit：bac05e8e908066488cb0eb62e2e262c83e08069a
- 回退命令：git -C moonvorbis reset --hard bac05e8

## 1 干净门禁（moon clean 后）

| 步骤 | 命令 | 结果 |
|---|---|---|
| 格式 | moon fmt --check | 通过，无待改文件 |
| 检查 | moon check --target wasm-gc --deny-warn | 退出码 0 |
| 构建 | moon build --target wasm-gc | 退出码 0，产出 moonvorbis.wasm |
| 测试 wasm-gc | moon test --target wasm-gc | Total tests: 82, passed: 82, failed: 0 |
| 测试 js | moon test --target js | Total tests: 82, passed: 82, failed: 0 |

## 2 对拍（与 libvorbis / libsndfile）

| 脚本 | 用例数 | 结果 |
|---|---|---|
| tools/residue_sweep.py | 14 | 全部通过，corr 1.000000 |
| tools/floor0_sweep.py | 9 | 全部通过，corr 1.000000（1 组双方静音） |
| tools/granule_sweep.py | 12 | 全部通过，帧数逐个吻合 |
| tools/real_corpus.py | 56 | 0 异常（见下方实跑输出） |

## 3 产物一致性

- 重编 release wasm 后，与命令行产物逐字节相同（CLI_WASM_IDENTICAL）
- 新 demo/moonvorbis.wasm 与旧版解码 demo/sample.ogg 输出逐字节相同（OUTPUT_IDENTICAL）
- python tools/wasm_contract.py 输出「契约校验: 通过」

## 4 边界（不支持的输入走 Err，不 panic）

| 输入 | 结果 |
|---|---|
| 截断一半 | Err: truncated Ogg page body |
| 只留 1 字节 | Err: truncated Ogg page header |
| 错误 magic | Err: not an Ogg page (bad magic) |
| 空文件 | Err: no complete Vorbis header |
| CRC 损坏 | Err: Ogg page CRC mismatch |
| 随机字节 | Err: not an Ogg page (bad magic) |
| **panic 计数** | **0 / 6** |

## 5 全新工程安装 + README 示例（修后）

- moon add LL728/moonvorbis → Using cached LL728/moonvorbis@0.1.4
- moon add moonbitlang/x@0.5.5 → 成功
- 按 README 修后示例（含 options(is_main: true)）moon run . → 采样率 44100 Hz，声道 2，样本 44100，out.wav 176444 字节

## 6 本次改动

| 文件 | 改动 |
|---|---|
| decoder.mbt | 空 packet 守卫（EOS 0 字节包不再越界） |
| vorbis_stream.mbt | decode_ogg 对无完整头部输入返回 Err |
| decoder_wbtest.mbt | 空 packet 回归测试 |
| moonvorbis_wbtest.mbt | decode_ogg 端到端 + 非法输入边界测试 |
| README.md | 依赖锁 0.5.5、示例补 is_main、补运行环境与输入范围、用例数 79→82 |
| CHANGELOG.md | 未发布段补两条修复 |
| demo/moonvorbis.wasm | 随源码重编（输出与原产物逐字节相同） |

## 7 推送与 CI

- 回退基线：`bac05e8e908066488cb0eb62e2e262c83e08069a`（`git reset --hard bac05e8`）
- 推送内容：`7416c54`、`5eee547`（作者均为 `LL728 <LL728@users.noreply.github.com>`）
- 首次推送后 CI run 46912277065 **失败**：CI 装最新版 MoonBit，`--deny-warn` 报 8 处弃用
  （`Double::from_int` x3、`Int64::from_int` x1、`Buffer::write_bytes` x4）。本机
  moon 0.1.20261104 看不到这些告警。
- 修复提交 `8a3d54b` 后 CI run 46913230420 **success**（check-build-test 全绿）。
- 本地复测：82 用例 wasm-gc / js 全通过；wasm 产物与命令行产物逐字节相同。
