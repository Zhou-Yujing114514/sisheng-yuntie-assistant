import 'package:flutter/material.dart';
import '../services/prefs.dart';

/// 需求 4.4：所有「需要告诉用户的事」，首次使用相应功能时弹提示框，
/// 用户勾选「不再提示」后下次不再弹（常规逻辑）。
class Notice {
  /// 显示一次性提示。key 唯一标识一条提示。
  static Future<void> showOnce({
    required BuildContext context,
    required String key,
    required String title,
    required String message,
    String confirmText = '我知道了',
  }) async {
    if (await Prefs.noticeSeen(key)) return;
    if (!Navigator.of(context).mounted) return;

    bool noMore = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return StatefulBuilder(builder: (ctx, setState) {
          return AlertDialog(
            title: Row(
              children: <Widget>[
                const Icon(Icons.info_outline, color: Color(0xFF2F7CF6)),
                const SizedBox(width: 8),
                Expanded(child: Text(title)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(message),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Checkbox(
                        value: noMore,
                        onChanged: (bool? v) =>
                            setState(() => noMore = v ?? false),
                      ),
                      const Text('不再提示', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(confirmText),
              ),
            ],
          );
        });
      },
    );
    if (noMore) await Prefs.markNoticeSeen(key);
  }
}
