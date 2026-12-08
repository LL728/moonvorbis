#!/usr/bin/env python3
"""给 wasm 产物注入 third_party_notices 自定义段。

## 为什么需要它

`demo/moonvorbis.wasm` 是二进制再分发物，静态链接了 MoonBit core 的 math / buffer /
encoding：core 的 NOTICE 载有 International Digital Economy Academy 归属，其
`exp` 等数学函数又源自 fdlibm（Sun Microsystems，经 V8 转写）。fdlibm 许可要求
「notice is preserved」，V8 的 BSD 条款要求「二进制分发须在文档中复现版权声明与
免责声明」，Apache-2.0 §4(d) 要求 NOTICE 中的归属声明整体随附。仅在仓库里放
`THIRD_PARTY_NOTICES.md` 只覆盖源码分发；二进制本体也需带可机读的指引，否则
下游拿走单个 .wasm 时无从得知义务。

WebAssembly 的自定义段（section id 0）是规范允许的存在，任何运行时都会跳过，
不影响执行。本脚本在 `.wasm` 末尾追加一个名为 `third_party_notices` 的段。

## 用法

    # 注入（构建后跑一次；已有同段则先剥离再追加，可重复执行）
    python tools/add_notice_section.py demo/moonvorbis.wasm

    # 只校验：段存在且内容包含关键字符串
    python tools/add_notice_section.py --verify demo/moonvorbis.wasm

退出码 0 = 成功/校验通过，1 = 校验失败。
"""
import struct
import sys

SECTION_NAME = b"third_party_notices"

NOTICE = (
    b"moonvorbis third-party notices. "
    b"This product includes software developed at "
    b"International Digital Economy Academy (https://www.idea.edu.cn/). "
    b"This binary statically links fdlibm-derived math from MoonBit core. "
    b"Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved. "
    b"Developed at SunSoft, a Sun Microsystems, Inc. business. "
    b"Permission to use, copy, modify, and distribute this software is freely granted, "
    b"provided that this notice is preserved. "
    b"Binary distribution must reproduce the copyright notice and disclaimer; "
    b"see THIRD_PARTY_NOTICES.md in the repository for full texts "
    b"(fdlibm, V8 BSD-3-Clause, MoonBit core Apache-2.0)."
)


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
    payload = uleb(len(name)) + name + NOTICE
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
                checks = [
                    b"Sun Microsystems",
                    b"this notice is preserved",
                    b"THIRD_PARTY_NOTICES.md",
                    b"International Digital Economy Academy",
                    b"idea.edu.cn",
                ]
                missing = [c.decode() for c in checks if c not in body]
                if missing:
                    print(f"FAIL: 段存在但缺少关键内容 {missing}")
                    return 1
                print(f"OK: {path} 含 third_party_notices 段（{len(body)} 字节）")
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
