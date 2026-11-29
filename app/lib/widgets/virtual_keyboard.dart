import 'package:flutter/material.dart';
import '../services/bridge.dart';

/// 需求 4.3：内置电脑键盘，可在输入法与内置键盘间切换。
/// 点击按键通过 Bridge 注入到 VNC 会话（原生侧实现）。
class VirtualKeyboard extends StatelessWidget {
  final bool visible;
  final VoidCallback onToggle;

  const VirtualKeyboard({
    Key? key,
    required this.visible,
    required this.onToggle,
  }) : super(key: key);

  static const List<List<String>> _rows = <List<String>>[
    <String>['Esc', 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'Del'],
    <String>['`', '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=', 'Backspace'],
    <String>['Tab', 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', '[', ']', '\\'],
    <String>['Caps', 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';', "'", 'Enter'],
    <String>['Shift', 'Z', 'X', 'C', 'V', 'B', 'N', 'M', ',', '.', '/', 'Shift'],
    <String>['Ctrl', 'Alt', 'Space', 'Alt', 'Ctrl', '←', '↑', '↓', '→'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton.icon(
              onPressed: onToggle,
              icon: Icon(visible ? Icons.keyboard_hide : Icons.keyboard),
              label: Text(visible ? '收起键盘' : '内置电脑键盘'),
            ),
          ],
        ),
        if (visible)
          Container(
            color: const Color(0xFF1A2340),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              children: _rows.map((List<String> row) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: row.map((String k) {
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: SizedBox(
                        width: _keyWidth(k),
                        height: 34,
                        child: ElevatedButton(
                          style: ButtonStyle(
                            backgroundColor: MaterialStateProperty.all<Color>(
                                const Color(0xFF33415F)),
                            foregroundColor:
                                MaterialStateProperty.all<Color>(Colors.white),
                            padding: MaterialStateProperty.all<EdgeInsetsGeometry>(
                                EdgeInsets.zero),
                            minimumSize:
                                MaterialStateProperty.all<Size>(Size.zero),
                          ),
                          onPressed: () => Bridge.sendKey(k),
                          child: Text(
                            k,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  double _keyWidth(String k) {
    if (k == 'Space') return 90;
    if (k == 'Backspace' || k == 'Enter' || k == 'Shift' || k == 'Caps') return 52;
    if (k.startsWith('F') || k == 'Esc' || k == 'Del' || k == 'Tab') return 38;
    return 34;
  }
}
