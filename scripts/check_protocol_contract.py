#!/usr/bin/env python3
"""Offline regression check of core MAX protocol identities.

The baseline cross-checks the previously inspected Maxim (Dart), RuMax (Rust)
and LibeNet/Kolibri implementations. It does not assert server acceptance.
"""
from pathlib import Path
import re

root = Path(__file__).resolve().parent.parent
rust = (root / 'native/libenet_pulse/src/protocol/opcodes.rs').read_text()
dart = (root / 'lib/core/protocol/opcode_map.dart').read_text()
packet = (root / 'native/libenet_pulse/src/protocol/packet.rs').read_text()
codec = (root / 'native/libenet_pulse/src/protocol/codec.rs').read_text()

codes = {
    ('SESSION_INIT', 'sessionInit'): 6,
    ('LOGIN', 'login'): 19,
    ('CHAT_HISTORY', 'chatHistory'): 49,
    ('CHAT_MEDIA', 'chatMedia'): 51,
    ('MSG_SEND', 'msgSend'): 64,
    ('MSG_TYPING', 'msgTyping'): 65,
    ('MSG_EDIT', 'msgEdit'): 67,
    ('MSG_DELETE', 'msgDelete'): 66,
    ('FILE_DOWNLOAD', 'fileDownload'): 88,
    ('VIDEO_PLAY', 'videoPlay'): 83,
    ('VIDEO_CHAT_START', 'videoChatStart'): 76,
    ('MSG_SEARCH', 'msgSearch'): 73,
}
for (rust_name, dart_name), expected in codes.items():
    assert re.search(rf'pub const {rust_name}: u16\s*=\s*{expected}\s*;', rust), rust_name
    assert re.search(rf'static const int {dart_name}\s*=\s*{expected}\s*;', dart), dart_name

assert 'pub const HEADER_SIZE: usize = 10' in packet
assert 'seq.to_be_bytes()' in codec
assert 'opcode.to_be_bytes()' in codec
assert '0x00FF_FFFF' in codec, 'Length flag must not become a 32-bit allocation'
assert 'MAX_BUFFER_SIZE: usize = 16 * 1024 * 1024' in (
    root / 'native/libenet_pulse/src/protocol/framing.rs'
).read_text()
print(f'PASS: {len(codes)} cross-language opcode fixtures, frame/header and size checks')
