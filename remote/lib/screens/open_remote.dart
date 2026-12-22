import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../store/remotes.dart';
import 'ac_screen.dart';
import 'keys_screen.dart';

Widget openRemote(Remotes remotes, SavedRemote r) =>
    r.kind == Kind.ac ? AcScreen(remotes: remotes, id: r.id) : KeysScreen(remotes: remotes, id: r.id);
