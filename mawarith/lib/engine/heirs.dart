/// Heirs the calculator supports, in display order.
enum Heir {
  husband,
  wife,
  son,
  daughter,
  sonsSon,
  sonsDaughter,
  father,
  mother,
  grandfather,
  grandmotherM,
  grandmotherF,
  fullBrother,
  fullSister,
  patBrother,
  patSister,
  matBrother,
  matSister,
  fullNephew,
  patNephew,
  fullUncle,
  patUncle,
  fullCousin,
  patCousin,
}

enum Gender { male, female }

/// Which rulings to follow where the schools differ.
/// - [saudi]: the Hanbali school applied by Saudi courts.
/// - [egypt]: Egyptian Inheritance Law No. 77 of 1943.
enum School { saudi, egypt }

extension HeirInfo on Heir {
  /// The most of this heir there can be.
  int get maxCount => switch (this) {
        Heir.husband || Heir.father || Heir.mother || Heir.grandfather || Heir.grandmotherM || Heir.grandmotherF => 1,
        Heir.wife => 4,
        _ => 30,
      };

  bool get isMale => switch (this) {
        Heir.husband ||
        Heir.son ||
        Heir.sonsSon ||
        Heir.father ||
        Heir.grandfather ||
        Heir.fullBrother ||
        Heir.patBrother ||
        Heir.matBrother ||
        Heir.fullNephew ||
        Heir.patNephew ||
        Heir.fullUncle ||
        Heir.patUncle ||
        Heir.fullCousin ||
        Heir.patCousin =>
          true,
        _ => false,
      };

  /// Whether this heir can exist for a deceased of [g].
  bool allowedFor(Gender g) => switch (this) {
        Heir.husband => g == Gender.female,
        Heir.wife => g == Gender.male,
        _ => true,
      };
}

/// Heirs grouped for the input screen.
const heirGroups = <String, List<Heir>>{
  'g_spouse': [Heir.husband, Heir.wife],
  'g_children': [Heir.son, Heir.daughter, Heir.sonsSon, Heir.sonsDaughter],
  'g_parents': [Heir.father, Heir.mother, Heir.grandfather, Heir.grandmotherM, Heir.grandmotherF],
  'g_siblings': [Heir.fullBrother, Heir.fullSister, Heir.patBrother, Heir.patSister, Heir.matBrother, Heir.matSister],
  'g_others': [Heir.fullNephew, Heir.patNephew, Heir.fullUncle, Heir.patUncle, Heir.fullCousin, Heir.patCousin],
};
