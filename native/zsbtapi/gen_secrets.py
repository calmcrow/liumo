#!/usr/bin/env python3
"""Generate XOR-obfuscated secrets.inc and matching Dart id constants.

The plaintext configuration lives only in this build-time script; the shipped
binary contains only encrypted bytes, so `strings libzsbtapi.so` finds nothing.
"""
import pathlib
import random

HERE = pathlib.Path(__file__).resolve().parent
DART_OUT = HERE.parent.parent / "lib" / "core" / "api_ids.dart"

# Plaintext config lives in secrets.json (NOT part of the open-source release).
# The build fails with a clear message when it is missing.
import json
_cfg_path = HERE / "secrets.json"
if not _cfg_path.exists():
    raise SystemExit(
        "native/zsbtapi/secrets.json is missing.\n"
        "This private file holds the endpoint configuration and is not part of\n"
        "the open-source release. Provide one with the following keys:\n"
        "  BASE_URL, CDN, SIGN_SECRET, EP_* (endpoint paths)."
    )
SECRETS = json.loads(_cfg_path.read_text(encoding="utf-8"))
_missing = [k for k in (
    "BASE_URL","CDN","SIGN_SECRET","EP_FEATURED","EP_HOME_VIDEO","EP_HOME_TEACHER",
    "EP_TEACHER_DETAIL","EP_RUBBING_DETAIL","EP_WORD_LIST","EP_SORT_CONFIG",
    "EP_SORT_CONTENT","EP_RUBBING_PAGES","EP_WORD_COORDS","EP_IMPRINT_LIST",
    "EP_IMPRINT_ROLLS","EP_IMPRINT_PAGES","EP_AUTHOR_GROUPS","EP_AUTHOR_RUBBINGS",
    "EP_RADICAL_DATA","EP_STRUCTURE_DATA","EP_SINGLE_LIST","EP_VIDEO_PLAY",
    "EP_DICT_SEARCH","EP_RUBBING_SEARCH","EP_RUBBING_SUGGEST") if k not in SECRETS]
if _missing:
    raise SystemExit("secrets.json is missing keys: " + ", ".join(_missing))

# Stable order so generated ids do not shuffle between builds.
KEYS = list(SECRETS.keys())
ID_START = 1000
ids = {k: ID_START + i for i, k in enumerate(KEYS)}

# Random per-project key, embedded only in the generated C file.
rng = random.Random(0x5A47)
key = bytes(rng.randrange(1, 256) for _ in range(16))


def c_bytes(data: bytes) -> str:
    return "{" + ",".join(str(b) for b in data) + "}"


def enc(text: str) -> bytes:
    raw = text.encode("utf-8")
    return bytes(raw[i] ^ key[i % len(key)] for i in range(len(raw)))


inc = ["// GENERATED FILE - do not edit. Run gen_secrets.py to regenerate."]
inc.append("#include <array>")
inc.append("#include <cstddef>")
inc.append("#include <cstdint>")
inc.append("#include <span>")
for k in KEYS:
    inc.append(f"inline constexpr std::int32_t ZSBT_ID_{k} = {ids[k]};")
inc.append("")
inc.append(f"inline constexpr std::size_t ZSBT_KEY_SIZE = {len(key)};")
inc.append(f"inline constexpr std::array<std::uint8_t, {len(key)}> ZSBT_XOR_KEY_AS_ARRAY = {c_bytes(key)};")
inc.append("")
inc.append(f"inline constexpr std::size_t ZSBT_SECRET_COUNT = {len(KEYS)};")
inc.append("")
inc.append("struct SecretEntry {")
inc.append("  std::int32_t id;")
inc.append("  std::span<const std::uint8_t> data;")
inc.append("};")
inc.append("")
for k in KEYS:
    e = enc(SECRETS[k])
    name = "kData" + k.title().replace("_", "")
    inc.append(f"inline constexpr std::array<std::uint8_t, {len(e)}> {name} = {c_bytes(e)};")
inc.append("")
inc.append('inline constexpr std::array<const SecretEntry, ' + str(len(KEYS)) + '> kSecrets = {')
for k in KEYS:
    e = enc(SECRETS[k])
    name = "kData" + k.title().replace("_", "")
    inc.append('  SecretEntry{ZSBT_ID_' + k + ', std::span{ ' + name + '.data(), ' + name + '.size() } },')
inc.append("};")
inc.append("")
(HERE / "secrets.inc").write_text("\n".join(inc), encoding="utf-8")

# Dart side: only numeric ids, no plaintext.
dart = [
    "// GENERATED FILE - do not edit. Run gen_secrets.py to regenerate.",
    "/// Numeric ids for the obfuscated native config store.",
    "abstract final class ApiIds {",
]
for k in KEYS:
    dart.append(f"  static const int {k.lower()} = {ids[k]};")
dart.append("}")
dart.append("")
DART_OUT.write_text("\n".join(dart), encoding="utf-8")

print(f"generated {len(KEYS)} obfuscated secrets -> secrets.inc, {DART_OUT}")
