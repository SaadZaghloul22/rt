import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/portrait.dart';
import 'shapes.dart';

/// The person drawn in the pictures and the last face shape found.
class LookState extends ChangeNotifier {
  final SharedPreferences prefs;
  Person person;
  FaceShape? shape;

  LookState(this.prefs)
      : person = Person(
          woman: prefs.getBool('woman') ?? false,
          skin: (prefs.getInt('skin') ?? 1).clamp(0, Tint.skins.length - 1),
          hair: (prefs.getInt('hair') ?? 0).clamp(0, Tint.hairs.length - 1),
        ),
        shape = FaceShape.values.asNameMap()[prefs.getString('shape')];

  void edit({bool? woman, int? skin, int? hair}) {
    person = Person(woman: woman ?? person.woman, skin: skin ?? person.skin, hair: hair ?? person.hair);
    prefs.setBool('woman', person.woman);
    prefs.setInt('skin', person.skin);
    prefs.setInt('hair', person.hair);
    notifyListeners();
  }

  void found(FaceShape s) {
    shape = s;
    prefs.setString('shape', s.name);
    notifyListeners();
  }
}
