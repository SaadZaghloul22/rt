# Where the codes come from

- `assets/data/signals.gz` and `codes.gz` are written by `build_codes.py`.
- Televisions, receivers, fans, projectors and speakers: Flipper-IRDB (CC0 1.0), https://github.com/Lucaslhm/Flipper-IRDB
- Air conditioners: signals recorded from the encoders of IRremoteESP8266 (LGPL 2.1),
  https://github.com/crankyoldgit/IRremoteESP8266. `ac_states.cpp` records them (needs its test
  headers, with `IRsend_test.h` patched to append every mark and space to `g_out`),
  `ac_verify.cpp` decodes every recorded state back and compares mode, temperature and fan.
- The library itself is not part of the app.
