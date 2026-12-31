#!/usr/bin/env python3
"""给 wasm 产物注入 third_party_notices 自定义段。

## 为什么需要它

`demo/moonvorbis.wasm` 是二进制再分发物，静态链接了 MoonBit core 的 math / buffer /
encoding：core 的 NOTICE 载有 International Digital Economy Academy 归属，其
`exp` 等数学函数又源自 fdlibm（Sun Microsystems，经 V8 / musl / FreeBSD 转写）。
fdlibm 许可要求「notice is preserved」，V8 的 BSD 条款要求「二进制分发须在文档中
复现版权声明与免责声明」，Apache-2.0 §4(d) 要求 NOTICE 中的归属声明整体随附。
因此自定义段内嵌仓库根目录 `NOTICE`（moonbitlang/core NOTICE 的完整原文），
而不是只放一个指向外部文件的指针——下游单独拿走 .wasm 也能读到全部归属声明。

WebAssembly 的自定义段（section id 0）是规范允许的存在，任何运行时都会跳过，
不影响执行。本脚本在 `.wasm` 末尾追加一个名为 `third_party_notices` 的段。

## 用法

    # 注入（构建后跑一次；已有同段则先剥离再追加，可重复执行）
    python tools/add_notice_section.py demo/moonvorbis.wasm

    # 只校验：段存在且内容包含关键字符串
    python tools/add_notice_section.py --verify demo/moonvorbis.wasm

退出码 0 = 成功/校验通过，1 = 校验失败。
"""
import sys
from pathlib import Path

SECTION_NAME = b"third_party_notices"
REPO_ROOT = Path(__file__).resolve().parent.parent
NOTICE_FILE = REPO_ROOT / "NOTICE"
NOTICE_SOURCE_COMMIT = "a17e86dcb672278329f5aac2f86e8605448de1de"

REQUIRED_MARKERS = [
    b"International Digital Economy Academy (https://www.idea.edu.cn/)",
    b"Sun Microsystems",
    b"this notice is preserved",
    b"V8 project authors",
    b"musl",
    b"FreeBSD Project",
    b"Orson Peters",
]


def full_notice():
    """仓库根目录 NOTICE 的字节内容（统一为 LF 换行）。"""
    raw = NOTICE_FILE.read_bytes().replace(b"\r\n", b"\n")
    if not raw.strip():
        raise SystemExit(f"FAIL: {NOTICE_FILE} 为空")
    return raw


def notice_body():
    """自定义段内容：短抬头 + NOTICE 原文（逐字）+ 指向说明文档的尾注。"""
    notice = full_notice()
    header = (
        b"moonvorbis third-party notices.\n"
        b"This binary statically links MoonBit core. "
        b"The full moonbitlang/core NOTICE is reproduced verbatim below.\n"
        b"Source: https://github.com/moonbitlang/core/blob/"
        + NOTICE_SOURCE_COMMIT.encode()
        + b"/NOTICE\n\n"
    )
    footer = (
        b"\nFor license texts and explanations see THIRD_PARTY_NOTICES.md "
        b"and NOTICE distributed with moonvorbis.\n"
    )
    return header + notice + footer


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def read_uleb(d, i):
    n = 0
    s = 0
    while True:
        b = d[i]
        i += 1
        n |= (b & 0x7F) << s
        s += 7
        if not b & 0x80:
            return n, i


def strip_notice(d):
    """剥离已有的 third_party_notices 段，返回 (新字节, 剥离个数)。"""
    if len(d) < 8:
        return d, 0
    out = bytearray(d[:8])
    i = 8
    removed = 0
    while i < len(d):
        start = i
        sid = d[i]
        i += 1
        size, i = read_uleb(d, i)
        payload = d[i:i + size]
        i += size
        keep = True
        if sid == 0:
            nlen, j = read_uleb(payload, 0)
            name = payload[j:j + nlen]
            if name == SECTION_NAME:
                keep = False
                removed += 1
        if keep:
            out += d[start:i]
    return bytes(out), removed


def build_section():
    name = SECTION_NAME
    payload = uleb(len(name)) + name + notice_body()
    return b"\x00" + uleb(len(payload)) + payload


def verify(path):
    d = open(path, "rb").read()
    i = 8
    while i < len(d):
        sid = d[i]
        i += 1
        size, i = read_uleb(d, i)
        payload = d[i:i + size]
        i += size
        if sid == 0:
            nlen, j = read_uleb(payload, 0)
            if payload[j:j + nlen] == SECTION_NAME:
                body = payload[j + nlen:]
                flat = b" ".join(body.split())
                missing = [
                    m.decode()
                    for m in REQUIRED_MARKERS
                    if b" ".join(m.split()) not in flat
                ]
                if full_notice() not in body:
                    missing.append("NOTICE 全文")
                if b"THIRD_PARTY_NOTICES.md" not in body:
                    missing.append("THIRD_PARTY_NOTICES.md")
                if missing:
                    print(f"FAIL: 段存在但缺少关键内容 {missing}")
                    return 1
                print(
                    f"OK: {path} 含 third_party_notices 段（{len(body)} 字节，"
                    f"已内嵌 NOTICE 全文 {len(full_notice())} 字节）"
                )
                return 0
    print(f"FAIL: {path} 未找到 third_party_notices 段")
    return 1


def inject(path):
    d = open(path, "rb").read()
    base, removed = strip_notice(d)
    out = base + build_section()
    open(path, "wb").write(out)
    print(
        f"OK: {path}  {len(d)} -> {len(out)} 字节"
        f"（剥离旧段 {removed} 个，追加 1 个）"
    )
    return 0


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 2
    if args[0] == "--verify":
        if len(args) < 2:
            print("用法: add_notice_section.py --verify <file.wasm>")
            return 2
        return verify(args[1])
    rc = 0
    for p in args:
        rc |= inject(p)
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
