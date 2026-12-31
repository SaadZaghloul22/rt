import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/say.dart';

enum Power { off, on, cranking, running }

enum Gear {
  p('P'),
  r('R'),
  n('N'),
  d('D');

  final String label;
  const Gear(this.label);
}

/// The car behind the dashboard: engine, automatic gearbox, temperatures, switches and faults.
/// [tick] moves everything forward; nothing here draws or plays sound.
class Cluster extends ChangeNotifier {
  static const idle = 850.0;
  static const redline = 6500.0;
  static const topSpeed = 210.0;
  static const _ratios = [128.0, 72.0, 47.0, 34.0, 26.5, 21.5];

  Power power = Power.off;
  Gear gear = Gear.p;
  double rpm = 0;
  double speed = 0;
  double fuel = .62;
  double temp = .12;
  double km = 48213;
  bool gas = false;
  bool brake = false;

  bool belt = false;
  bool doorOpen = false;
  bool handbrake = true;
  bool low = false;
  bool high = false;
  bool fog = false;
  bool left = false;
  bool right = false;
  bool hazard = false;

  /// Lamp ids switched on by a fault, on top of what the car's own state shows.
  final faults = <String>{};
  static const possibleFaults = ['oil', 'temp', 'battery', 'brake', 'steering', 'airbag', 'engine', 'abs', 'esp', 'tpms'];

  /// Changes only when a switch, a lamp or the gear does, so widgets need not rebuild with every needle move.
  final discrete = ValueNotifier<int>(0);

  @override
  void notifyListeners() {
    super.notifyListeners();
    discrete.value = Object.hash(power, gear, gas, brake, belt, doorOpen, handbrake, low, high, fog, left, right, hazard, Object.hashAllUnordered(lit));
  }

  @override
  void dispose() {
    discrete.dispose();
    super.dispose();
  }

  /// Adds one fault that is not there yet; null when all of them are.
  String? breakSomething(Random rnd) {
    final left = possibleFaults.where((f) => !faults.contains(f)).toList();
    if (left.isEmpty) return null;
    final f = left[rnd.nextInt(left.length)];
    faults.add(f);
    notifyListeners();
    return f;
  }

  void repair(String id) {
    faults.remove(id);
    if (id == 'temp') temp = .5;
    notifyListeners();
  }

  double _sinceOn = 99;
  double _crank = 0;
  double _blink = 0;
  int _step = 0;

  bool get running => power == Power.running;
  bool get blinkOn => _blink % .8 < .42;
  bool get blinking => power != Power.off && (left || right || hazard);

  /// The self-test: every lamp lights for a moment when the ignition comes on.
  bool get selfTest => power != Power.off && _sinceOn < 2.2;
  int get step => _step + 1;

  /// Why the start button did nothing, or null when it worked.
  String? pressStart() {
    switch (power) {
      case Power.off:
        if (gear != Gear.p && gear != Gear.n) return say('لازم الفتيس يبقى على P أو N عشان تدوّر.', 'يجب أن يكون القير على P أو N لتشغيل السيارة.');
        _sinceOn = 0;
        power = brake ? Power.cranking : Power.on;
        _crank = 0;
        notifyListeners();
        return brake ? null : say('الكهربا اشتغلت بس. عشان تدوّر الموتور: دوس فرامل وبعدين START.', 'اشتغلت الكهرباء فقط. لتشغيل المحرك: اضغط الفرامل ثم START.');
      case Power.on:
        if (!brake) {
          power = Power.off;
        } else {
          if (gear != Gear.p && gear != Gear.n) return say('لازم الفتيس يبقى على P أو N عشان تدوّر.', 'يجب أن يكون القير على P أو N لتشغيل السيارة.');
          power = Power.cranking;
          _crank = 0;
        }
        notifyListeners();
        return null;
      case Power.cranking:
        return null;
      case Power.running:
        if (speed > 1) return say('أقف الأول، وبعدين اطفي الموتور.', 'قف أولًا ثم أطفئ المحرك.');
        power = Power.off;
        gas = false;
        notifyListeners();
        return null;
    }
  }

  /// Why the lever did not move, or null when it did.
  String? shift(Gear to) {
    if (to == gear) return null;
    if (power == Power.off) return say('شغّل الكهربا الأول.', 'شغّل الكهرباء أولًا.');
    if (gear == Gear.p && !brake) return say('دوس فرامل عشان تخرج من P.', 'اضغط الفرامل لتخرج من P.');
    if ((to == Gear.p || to == Gear.r) && speed > 3) return say('أقف خالص قبل ${to.label}.', 'قف تمامًا قبل ${to.label}.');
    if (to == Gear.d && gear == Gear.r && speed > 3) return say('أقف خالص قبل D.', 'قف تمامًا قبل D.');
    gear = to;
    _step = 0;
    notifyListeners();
    return null;
  }

  void set(VoidCallback change) {
    change();
    notifyListeners();
  }

  void toggleLeft() => set(() {
        left = !left;
        if (left) right = false;
      });

  void toggleRight() => set(() {
        right = !right;
        if (right) left = false;
      });

  void tick(double dt) {
    if (dt <= 0) return;
    dt = min(dt, .1);
    if (power != Power.off) _sinceOn += dt;
    if (blinking) {
      _blink += dt;
    } else {
      _blink = 0;
    }
    switch (power) {
      case Power.off:
      case Power.on:
        rpm = max(0, rpm - 3200 * dt);
        _coast(dt);
      case Power.cranking:
        _crank += dt;
        rpm = 230 + 60 * sin(_crank * 40);
        if (_crank > .95) {
          power = Power.running;
          rpm = 1450;
        }
      case Power.running:
        _drive(dt);
    }
    if (running) {
      final aim = faults.contains('temp') ? 1.0 : .5;
      temp += (aim - temp) * dt * (faults.contains('temp') ? .5 : .045);
      fuel = max(0, fuel - rpm * dt * 1.6e-8 * 40);
    } else {
      temp += (.1 - temp) * dt * .01;
    }
    km += speed * dt / 3600;
    notifyListeners();
  }

  void _coast(double dt) {
    speed = max(0, speed - (brake ? 42 : (handbrake ? 18 : 4)) * dt);
  }

  void _drive(double dt) {
    final linked = (gear == Gear.d || gear == Gear.r) && (speed > .5 || gas);
    if (!linked) {
      final aim = gas ? 6100.0 : idle;
      rpm += (aim - rpm) * (1 - exp(-dt * (gas ? 2.6 : 3.4)));
      _coast(dt);
      return;
    }
    final limit = gear == Gear.r ? 38.0 : topSpeed;
    if (gas && !brake) {
      final pull = (gear == Gear.r ? 9 : 27) * pow(max(0, 1 - speed / limit), .8) * (handbrake ? .25 : 1);
      speed = min(limit, speed + pull * dt);
    } else {
      _coast(dt);
      if (!brake && !handbrake && speed < 6) speed = min(6, speed + 5 * dt);
    }
    if (gear == Gear.d) {
      final now = speed * _ratios[_step];
      if (now > (gas ? 5700 : 2600) && _step < _ratios.length - 1) _step++;
      if (now < 1350 && _step > 0) _step--;
    }
    final aim = max(idle, speed * (gear == Gear.r ? 110 : _ratios[_step])) + (gas ? 350 : 0);
    rpm += (min(aim, redline) - rpm) * (1 - exp(-dt * 7));
  }

  /// Every lamp the dashboard should show right now.
  Set<String> get lit {
    if (power == Power.off) return hazard && blinkOn ? {'turn_left', 'turn_right'} : const {};
    final out = <String>{...faults};
    if (selfTest) {
      out.addAll(['oil', 'temp', 'battery', 'brake', 'airbag', 'engine', 'abs', 'esp', 'tpms', 'fuel', 'steering']);
    }
    if (!running) out.addAll(['oil', 'battery']);
    if (!belt) out.add('seatbelt');
    if (doorOpen) out.add('door');
    if (handbrake) out.add('handbrake');
    if (fuel < .12) out.add('fuel');
    if (temp > .85) out.add('temp');
    if (low) out.add('low_beam');
    if (high) out.add('high_beam');
    if (fog) out.add('fog_front');
    if (blinkOn && blinking) {
      if (left || hazard) out.add('turn_left');
      if (right || hazard) out.add('turn_right');
    }
    return out;
  }
}
