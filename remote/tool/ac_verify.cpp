// Decodes every recorded state with the library's own receiver and compares it with what was asked.
#include <cstdio>
#include <fstream>
#include <iostream>
#include <map>
#include <sstream>
#include "IRac.h"
#include "IRrecv.h"
#include "IRsend_test.h"
#include "IRutils.h"
std::vector<uint32_t> g_out; uint32_t g_freq=0;
int main(int, char **v) {
  std::ifstream f(v[1]); std::string line; std::map<std::string, std::map<std::string,int>> bad; std::map<std::string,std::string> ex; std::map<std::string,int> n;
  IRsendTest tx(0); IRrecv rx(1);
  while (std::getline(f, line)) {
    std::stringstream s(line); std::string proto, model, state, freq, d; getline(s,proto,'|'); getline(s,model,'|'); getline(s,state,'|'); getline(s,freq,'|'); getline(s,d,'|');
    std::string id = proto + "_" + model; n[id]++;
    tx.reset(); std::stringstream ds(d); std::string x; int i=0; while (getline(ds,x,',')) tx.output[i++] = std::stoul(x); tx.last = i-1; if (i%2) {} 
    tx.makeDecodeResult();
    auto note=[&](const char*w, std::string e){ if(!bad[id][w]++) ex[id+w]=state+": "+e; };
    if (!rx.decode(&tx.capture)) { note("undecoded",""); continue; }
    stdAc::state_t st; 
    std::string got = typeToString(tx.capture.decode_type).c_str();
    if (!IRAcUtils::decodeToState(&tx.capture, &st)) { note("nostate", got); continue; }
    if (got != proto) note("proto", got);
    if (state == "off") { if (st.power) note("off-but-on",""); continue; }
    using namespace stdAc;
    opmode_t m = state[0]=='C'?opmode_t::kCool:state[0]=='H'?opmode_t::kHeat:state[0]=='D'?opmode_t::kDry:state[0]=='F'?opmode_t::kFan:opmode_t::kAuto;
    int t = std::stoi(state.substr(1,2)), fan = state[3]-'0';
    if (!st.power) note("power","");
    if (st.mode != m) note(("mode" + state.substr(0,1)).c_str(), IRac::opmodeToString(st.mode).c_str());
    if ((state[0]=='C'||state[0]=='H') && (int)(st.degrees+.5) != t) note("temp", std::to_string(st.degrees));
    if (state[0]=='C' && fan==0 && st.fanspeed != fanspeed_t::kAuto) note("fanauto", IRac::fanspeedToString(st.fanspeed).c_str());
    if (state[0]=='C' && fan==3 && !(st.fanspeed >= fanspeed_t::kHigh)) note("fanhigh", IRac::fanspeedToString(st.fanspeed).c_str());
    if (state[0]=='C' && fan==1 && !(st.fanspeed == fanspeed_t::kLow || st.fanspeed == fanspeed_t::kMin)) note("fanlow", IRac::fanspeedToString(st.fanspeed).c_str());
  }
  for (auto &k : n) { printf("%s:", k.first.c_str()); for (auto &b : bad[k.first]) printf(" %s=%d(%s)", b.first.c_str(), b.second, ex[k.first+b.first].c_str()); printf("\n"); }
}
