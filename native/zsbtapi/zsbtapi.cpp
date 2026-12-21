// SPDX-License-Identifier: GPL-3.0-or-later
//
// Obfuscated configuration store (C++20).
//
// Configuration values are generated into secrets.inc as XOR-obfuscated byte
// arrays. This only avoids embedding readable literals; the deterministic key
// is present in the binary and static analysis can recover every value. Do
// not treat this as protection for credentials or other secrets.
//
// Memory is fully automatic: the decrypted string lives in a std::string
// owned by a per-call object; no manual allocation anywhere in this TU.
#include <array>
#include <cstdint>
#include <span>
#include <string>

#include "secrets.inc"

namespace {

// Build-time XOR key (itself an obfuscated byte sequence).
constexpr const auto &kKey = ZSBT_XOR_KEY_AS_ARRAY;

// The encrypted table lives in secrets.inc (inline constexpr).

// Decrypts an entry into an owned std::string (automatic storage).
[[nodiscard]] std::string decrypt(const SecretEntry &entry) {
  std::string out;
  out.reserve(entry.data.size());
  for (std::size_t i = 0; i < entry.data.size(); ++i) {
    out.push_back(static_cast<char>(entry.data[i] ^ kKey[i % kKey.size()]));
  }
  return out;
}

}  // namespace

/// Fetch the decrypted configuration string for `id`.
/// Returns an empty string for an unknown id.
/// Lifetime note for FFI callers: the returned pointer stays valid until the
/// next f0a1() call (the value is held in a process-wide slot), which keeps
/// the Dart side free of any manual release bookkeeping.
/// Marked default-visibility: the TU is compiled with
/// -fvisibility=hidden, so this attribute is what keeps the FFI entry
/// points discoverable by DynamicLibrary lookups.
extern "C" __attribute__((visibility("default"))) const char *f0a1(std::int32_t id) noexcept {
  thread_local std::string slot;  // per-thread ownership; no manual free needed
  for (const SecretEntry &entry : kSecrets) {
    if (entry.id == id) {
      slot = decrypt(entry);
      return slot.c_str();
    }
  }
  slot.clear();
  return slot.c_str();
}

/// Compatibility no-op: ownership is automatic, nothing to release.
extern "C" __attribute__((visibility("default"))) void f0b2(const char *) noexcept {}
