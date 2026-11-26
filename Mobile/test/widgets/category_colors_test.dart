import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flux/app/modules/budget/views/widgets/category_editor.dart';

void main() {
  test('category colours round-trip between hex and Color', () {
    expect(toHex(parseHexColor('#3B82F6')), '#3B82F6');
    expect(toHex(parseHexColor('3b82f6')), '#3B82F6');
    expect(parseHexColor('#000'), const Color(0xFF000000)); // short form
    expect(parseHexColor('#80FF0000'), const Color(0x80FF0000)); // with alpha
    expect(parseHexColor('nope', fallback: Colors.pink), Colors.pink);
    expect(parseHexColor(null, fallback: Colors.pink), Colors.pink);
  });
}
