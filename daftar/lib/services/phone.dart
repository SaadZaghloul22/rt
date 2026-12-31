import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/models.dart';

/// The few things the Android side does for messages to all customers.
class Phone {
  Phone._();

  static const _channel = MethodChannel('daftar/phone');

  /// Package names of the WhatsApp apps on the phone: business first.
  static Future<List<String>> whatsapps() async {
    try {
      return await _channel.invokeListMethod<String>('whatsapps') ?? const [];
    } catch (e) {
      debugPrint('whatsapps: $e');
      return const [];
    }
  }

  static Future<bool> _bool(String method, Object args) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } catch (e) {
      debugPrint('$method: $e');
      return false;
    }
  }

  static Future<bool> openContacts(String path) => _bool('openContacts', path);

  /// WhatsApp's own "send to" screen with [text]; the owner picks who gets it and presses send there.
  static Future<bool> sendTo(String app, String text) => _bool('sendTo', {'app': app, 'text': text});

  static Future<bool> openApp(String app) => _bool('openApp', app);

  static Future<String> writeContacts(List<Customer> customers, String Function(Customer) number) async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'contacts'));
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'customers.vcf'));
    await file.writeAsString(vcards(customers, number), flush: true);
    return file.path;
  }
}

/// One vCard per customer, the way every contacts app imports them.
String vcards(List<Customer> customers, String Function(Customer) number) {
  String safe(String s) => s.trim().replaceAll(r'\', r'\\').replaceAll(';', r'\;').replaceAll(',', r'\,').replaceAll(RegExp(r'[\r\n]+'), ' ');
  final b = StringBuffer();
  for (final c in customers) {
    b.write('BEGIN:VCARD\r\nVERSION:3.0\r\nN:;${safe(c.name)};;;\r\nFN:${safe(c.name)}\r\nTEL;TYPE=CELL:${number(c)}\r\nEND:VCARD\r\n');
  }
  return b.toString();
}
