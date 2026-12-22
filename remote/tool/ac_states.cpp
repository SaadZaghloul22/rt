#include <cstdio>
#include <vector>
#include "IRac.h"
#include "ir_Kelon.h"
#include "IRsend_test.h"
#include "IRutils.h"
std::vector<uint32_t> g_out;
uint32_t g_freq = 38000;
// Every state of every protocol, as "protocol|model|state|freq|durations".
struct P { decode_type_t p; int model; };
static void emit(IRac &ac, const P &p, const char *state) {
  g_out.clear();
  if (p.p == decode_type_t::KELON) {
    // IRac::kelon() ends with setSupercool(false), which puts the previous mode back (always heat).
    IRKelonAc k(0);
    k.begin();
    k.setMode(IRKelonAc::convertMode(ac.next.mode));
    k.setFan(IRKelonAc::convertFan(ac.next.fanspeed));
    if (ac.next.mode == stdAc::opmode_t::kCool || ac.next.mode == stdAc::opmode_t::kHeat) k.setTemp(ac.next.degrees);
    k.setTogglePower(ac.next.power != ac.getStatePrev().power);
    k.send();
  } else if (!ac.sendAc()) { fprintf(stderr, "send failed %s\n", typeToString(p.p).c_str()); return; }
  printf("%s|%d|%s|%u|", typeToString(p.p).c_str(), p.model, state, g_freq);
  for (size_t i = 0; i < g_out.size(); i++) printf(i ? ",%u" : "%u", g_out[i]);
  printf("\n");
}
int main(int argc, char **) {
  const bool running = argc > 1;  // with any argument: the unit is already on (no power toggle bit)
  using namespace stdAc;
  std::vector<P> list = {
    {decode_type_t::COOLIX, -1}, {decode_type_t::MIDEA, -1}, {decode_type_t::GREE, 1}, {decode_type_t::GREE, 2}, {decode_type_t::LG, 1}, {decode_type_t::LG2, 2}, {decode_type_t::LG2, 3},
    {decode_type_t::SAMSUNG_AC, -1}, {decode_type_t::TCL112AC, 1}, {decode_type_t::TCL112AC, 2}, {decode_type_t::HAIER_AC, -1}, {decode_type_t::HAIER_AC_YRW02, 1}, {decode_type_t::HAIER_AC160, -1}, {decode_type_t::HAIER_AC176, 1},
    {decode_type_t::KELON, -1}, {decode_type_t::DAIKIN, -1}, {decode_type_t::DAIKIN2, -1}, {decode_type_t::DAIKIN152, -1}, {decode_type_t::DAIKIN216, -1}, {decode_type_t::DAIKIN160, -1},
    {decode_type_t::MITSUBISHI_AC, -1}, {decode_type_t::MITSUBISHI_HEAVY_152, -1}, {decode_type_t::MITSUBISHI_HEAVY_88, -1}, {decode_type_t::PANASONIC_AC, 1}, {decode_type_t::PANASONIC_AC, 4}, {decode_type_t::PANASONIC_AC, 5},
    {decode_type_t::FUJITSU_AC, 1}, {decode_type_t::FUJITSU_AC, 2}, {decode_type_t::SHARP_AC, 1}, {decode_type_t::SHARP_AC, 2}, {decode_type_t::TOSHIBA_AC, -1}, {decode_type_t::HITACHI_AC, -1}, {decode_type_t::HITACHI_AC1, 1}, {decode_type_t::HITACHI_AC344, -1}, {decode_type_t::HITACHI_AC424, -1},
    {decode_type_t::WHIRLPOOL_AC, 1}, {decode_type_t::CARRIER_AC64, -1}, {decode_type_t::ELECTRA_AC, -1}, {decode_type_t::KELVINATOR, -1}, {decode_type_t::TECO, -1}, {decode_type_t::NEOCLIMA, -1}, {decode_type_t::VESTEL_AC, -1}, {decode_type_t::GOODWEATHER, -1}, {decode_type_t::YORK, -1}, {decode_type_t::TECHNIBEL_AC, -1}, {decode_type_t::VOLTAS, 1}, {decode_type_t::AIRWELL, -1}, {decode_type_t::DELONGHI_AC, -1},
  };
  struct { opmode_t m; const char *n; int lo, hi; } modes[] = {{opmode_t::kCool, "C", 16, 30}, {opmode_t::kHeat, "H", 16, 30}, {opmode_t::kDry, "D", 24, 24}, {opmode_t::kFan, "F", 24, 24}, {opmode_t::kAuto, "A", 24, 24}};
  struct { fanspeed_t f; const char *n; } fans[] = {{fanspeed_t::kAuto, "0"}, {fanspeed_t::kLow, "1"}, {fanspeed_t::kMedium, "2"}, {fanspeed_t::kHigh, "3"}};
  for (auto &p : list) {
    IRac ac(0);
    state_t base;
    IRac::initState(&base);
    base.protocol = p.p; base.model = p.model; base.celsius = true; base.swingv = swingv_t::kOff; base.swingh = swingh_t::kOff; base.light = true; base.clock = -1; base.sleep = -1; base.beep = true; base.filter = false; base.clean = false; base.econo = false; base.turbo = false; base.quiet = false;
    base.command = ac_command_t::kControlCommand; base.iFeel = false; base.sensorTemperature = kNoTempValue;
    base.mode = opmode_t::kCool; base.fanspeed = fanspeed_t::kAuto; base.degrees = 24;
    // Off, from a running state.
    ac.next = base; ac.next.power = true; ac.markAsSent(); ac.next.power = false; emit(ac, p, "off");
    for (auto &m : modes) for (int t = m.lo; t <= m.hi; t++) for (auto &f : fans) {
      ac.next = base; ac.next.mode = m.m; ac.next.degrees = t; ac.next.fanspeed = f.f; ac.next.power = running; ac.markAsSent();
      ac.next.power = true; ac.next.mode = m.m; ac.next.degrees = t; ac.next.fanspeed = f.f;
      char s[16]; snprintf(s, sizeof s, "%s%02d%s", m.n, t, f.n);
      emit(ac, p, s);
    }
  }
}
