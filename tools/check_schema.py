#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在临时用户目录里部署 Rime schema 并抓取候选，输出 JSON。

只读 --shared-dir；所有写入都在 --user-dir 内。断言留给调用方（tests/smoke.ps1）。
RimeTraits 布局与 data_size 填充方式在 Weasel 0.16.3 / librime 1.11.2 上实测可用。
"""
import argparse
import ctypes
import json
import os
import re
import time
from ctypes import POINTER, Structure, byref, c_char_p, c_int, c_size_t, c_void_p

Bool = c_int
RimeSessionId = c_size_t


class RimeTraits(Structure):
    _fields_ = [
        ("data_size", c_int),
        ("shared_data_dir", c_char_p),
        ("user_data_dir", c_char_p),
        ("distribution_name", c_char_p),
        ("distribution_code_name", c_char_p),
        ("distribution_version", c_char_p),
        ("app_name", c_char_p),
        ("modules", POINTER(c_char_p)),
        ("min_log_level", c_int),
        ("log_dir", c_char_p),
        ("prebuilt_data_dir", c_char_p),
        ("staging_dir", c_char_p),
    ]


class RimeComposition(Structure):
    _fields_ = [
        ("length", c_int),
        ("cursor_pos", c_int),
        ("sel_start", c_int),
        ("sel_end", c_int),
        ("preedit", c_char_p),
    ]


class RimeCandidate(Structure):
    _fields_ = [
        ("text", c_char_p),
        ("comment", c_char_p),
        ("reserved", c_void_p),
    ]


class RimeMenu(Structure):
    _fields_ = [
        ("page_size", c_int),
        ("page_no", c_int),
        ("is_last_page", Bool),
        ("highlighted_candidate_index", c_int),
        ("num_candidates", c_int),
        ("candidates", POINTER(RimeCandidate)),
        ("select_keys", c_char_p),
    ]


class RimeContext(Structure):
    _fields_ = [
        ("data_size", c_int),
        ("composition", RimeComposition),
        ("menu", RimeMenu),
        ("commit_text_preview", c_char_p),
        ("select_labels", POINTER(c_char_p)),
    ]


def load_lib(dll_path):
    lib = ctypes.CDLL(dll_path)
    lib.RimeSetup.argtypes = [POINTER(RimeTraits)]
    lib.RimeInitialize.argtypes = [POINTER(RimeTraits)]
    lib.RimeFinalize.argtypes = []
    lib.RimeStartMaintenance.argtypes = [Bool]
    lib.RimeStartMaintenance.restype = Bool
    lib.RimeJoinMaintenanceThread.argtypes = []
    lib.RimeCreateSession.argtypes = []
    lib.RimeCreateSession.restype = RimeSessionId
    lib.RimeDestroySession.argtypes = [RimeSessionId]
    lib.RimeSelectSchema.argtypes = [RimeSessionId, c_char_p]
    lib.RimeSelectSchema.restype = Bool
    lib.RimeGetCurrentSchema.argtypes = [RimeSessionId, c_char_p, c_int]
    lib.RimeGetCurrentSchema.restype = Bool
    lib.RimeSimulateKeySequence.argtypes = [RimeSessionId, c_char_p]
    lib.RimeSimulateKeySequence.restype = Bool
    lib.RimeGetContext.argtypes = [RimeSessionId, POINTER(RimeContext)]
    lib.RimeGetContext.restype = Bool
    lib.RimeFreeContext.argtypes = [POINTER(RimeContext)]
    lib.RimeClearComposition.argtypes = [RimeSessionId]
    lib.RimeSetOption.argtypes = [RimeSessionId, c_char_p, Bool]
    lib.RimeSetOption.restype = Bool
    return lib


def read_menu(lib, sid):
    ctx = RimeContext()
    ctx.data_size = ctypes.sizeof(RimeContext) - 4
    if not lib.RimeGetContext(sid, byref(ctx)):
        raise RuntimeError("RimeGetContext 失败")
    try:
        candidates = []
        for i in range(ctx.menu.num_candidates):
            c = ctx.menu.candidates[i]
            candidates.append({
                "text": (c.text or b"").decode("utf-8", "replace"),
                "comment": (c.comment or b"").decode("utf-8", "replace"),
            })
        return {
            "page_size": ctx.menu.page_size,
            "page_no": ctx.menu.page_no,
            "candidates": candidates,
        }
    finally:
        lib.RimeFreeContext(byref(ctx))


def type_text(lib, sid, text):
    timings = []
    menu = {"page_size": 0, "candidates": []}
    for ch in text:
        started = time.perf_counter()
        if not lib.RimeSimulateKeySequence(sid, ch.encode("utf-8")):
            raise RuntimeError("SimulateKeySequence 失败: %r" % text)
        menu = read_menu(lib, sid)
        timings.append(round((time.perf_counter() - started) * 1000, 2))
    return menu, timings


def collect_log_errors(log_dir):
    errors = []
    if not os.path.isdir(log_dir):
        return errors
    for name in sorted(os.listdir(log_dir)):
        if not name.endswith(".log"):
            continue
        path = os.path.join(log_dir, name)
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            for lineno, line in enumerate(handle, 1):
                # librime/Weasel 的 glog 错误行形如
                # `E20261128 11:16:13.526852 15352 engine.cc:400] ...`，
                # 字面 `ERROR` 通常不存在，因此两种形式都要识别。
                if re.match(r"^E\d{8}\s", line) or "ERROR" in line:
                    errors.append("%s:%d: %s" % (name, lineno, line.strip()))
    return errors


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rime-dll", required=True)
    parser.add_argument("--shared-dir", required=True)
    parser.add_argument("--user-dir", required=True)
    parser.add_argument("--schema", default="luna_pinyin_emoji")
    parser.add_argument("--input", action="append", default=[])
    parser.add_argument("--emoji-off-input", action="append", default=[])
    parser.add_argument("--out", default=None)
    args = parser.parse_args()

    log_dir = os.path.join(args.user_dir, "log")
    os.makedirs(log_dir, exist_ok=True)

    lib = load_lib(args.rime_dll)
    traits = RimeTraits()
    traits.data_size = ctypes.sizeof(RimeTraits) - 4
    traits.shared_data_dir = args.shared_dir.encode("utf-8")
    traits.user_data_dir = args.user_dir.encode("utf-8")
    traits.distribution_name = b"Weasel"
    traits.distribution_code_name = b"rime.weasel"
    traits.distribution_version = b"0.16.3"
    traits.app_name = b"rime.emojiplus.check"
    traits.min_log_level = 1
    traits.log_dir = log_dir.encode("utf-8")

    result = {
        "deploy_ok": False,
        "schema_selected": False,
        "current_schema": "",
        "page_size": None,
        "inputs": {},
        "emoji_off": {},
        "log_errors": [],
    }

    lib.RimeSetup(byref(traits))
    lib.RimeInitialize(byref(traits))
    session = 0
    try:
        result["deploy_ok"] = bool(lib.RimeStartMaintenance(True))
        lib.RimeJoinMaintenanceThread()
        session = lib.RimeCreateSession()
        if not session:
            raise RuntimeError("RimeCreateSession 失败")
        result["schema_selected"] = bool(lib.RimeSelectSchema(session, args.schema.encode("utf-8")))
        buf = ctypes.create_string_buffer(256)
        if lib.RimeGetCurrentSchema(session, buf, len(buf)):
            result["current_schema"] = buf.value.decode("utf-8", "replace")

        for text in args.input:
            menu, timings = type_text(lib, session, text)
            result["inputs"][text] = {"candidates": menu["candidates"], "timings_ms": timings}
            result["page_size"] = menu["page_size"]
            lib.RimeClearComposition(session)

        if args.emoji_off_input:
            lib.RimeSetOption(session, b"emoji_suggestion", 0)
            for text in args.emoji_off_input:
                lib.RimeClearComposition(session)
                menu, timings = type_text(lib, session, text)
                result["emoji_off"][text] = {"candidates": menu["candidates"], "timings_ms": timings}
            lib.RimeSetOption(session, b"emoji_suggestion", 1)

        result["log_errors"] = collect_log_errors(log_dir)
    finally:
        if session:
            lib.RimeDestroySession(session)
        lib.RimeFinalize()

    payload = json.dumps(result, ensure_ascii=False, indent=2)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(payload + "\n")
    else:
        print(payload)


if __name__ == "__main__":
    main()
