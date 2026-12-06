// Whitebox tests for wasm_api.mbt.
// 浏览器 demo 的 JS 边界只走 decode_ogg_base64：base64 OGG 进、base64 WAV 出，
// 失败一律返回空字符串。这些测试锁住「成功非空 / 失败不崩」这两条契约。

///|
/// 合法 OGG 应产出非空的 base64 WAV；WAV 文件头 "RIFF" 的 base64 前缀是 "UklGR"。
test "decode_ogg_base64 合法输入产出 WAV" {
  let out = decode_ogg_base64(@base64.encode(ogg_sample()))
  @test.assert_eq(out.length() > 5, true)
  @test.assert_eq(out.has_prefix("UklGR"), true)
}

///|
/// 非法 base64 与「base64 合法但不是 OGG」都必须返回空字符串，不能抛异常穿出
/// WASM 边界。
test "decode_ogg_base64 非法输入返回空串" {
  @test.assert_eq(decode_ogg_base64("not base64!!"), "")
  @test.assert_eq(decode_ogg_base64(@base64.encode(b"not an ogg file")), "")
  @test.assert_eq(decode_ogg_base64(""), "")
}
