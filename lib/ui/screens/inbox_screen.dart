import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../services/notifications.dart';
import '../widgets/common.dart';
import 'orders_screen.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  @override
  void initState() {
    super.initState();
    Notifications.markRead();
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'همین حالا';
    if (d.inMinutes < 60) return '${fa(d.inMinutes)} دقیقه پیش';
    if (d.inHours < 24) return '${fa(d.inHours)} ساعت پیش';
    return '${fa(d.inDays)} روز پیش';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اعلان‌ها')),
      body: ValueListenableBuilder(
        valueListenable: Notifications.inbox,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'اعلانی ندارید',
              message: 'تغییر وضعیت سفارش‌ها و پیشنهادهای ویژه اینجا نمایش داده می‌شود.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final n = items[i];
              final orderId = (n.payload ?? '').startsWith('order:') ? asInt(n.payload!.substring(6)) : null;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Brand.red.withValues(alpha: 0.1),
                    child: const Icon(Icons.notifications_active_outlined, color: Brand.red),
                  ),
                  title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${n.body}\n${_ago(n.time)}', style: const TextStyle(height: 1.6)),
                  isThreeLine: true,
                  onTap: orderId == null ? null : () => push(context, OrderDetailScreen(orderId: orderId)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
