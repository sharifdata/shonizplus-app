import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void toast(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(message, style: const TextStyle(fontFamily: 'Vazirmatn')),
    backgroundColor: error ? const Color(0xFF8E1B1B) : Brand.ink,
    duration: Duration(seconds: error ? 4 : 2),
  ));
}

String errorText(Object e) => toApiException(e).message;

class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.contain, this.radius = 0});

  final String url;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (url.isEmpty) {
      child = const _ImagePlaceholder();
    } else {
      child = CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (_, __) => const _ImagePlaceholder(loading: true),
        errorWidget: (_, __, ___) => const _ImagePlaceholder(),
      );
    }
    if (radius > 0) child = ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
    return child;
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({this.loading = false});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF6F1EF),
      alignment: Alignment.center,
      child: loading
          ? null
          : Opacity(opacity: 0.35, child: Image.asset('assets/images/mark.png', width: 42)),
    );
  }
}

class PriceView extends StatelessWidget {
  const PriceView({
    super.key,
    required this.price,
    required this.finalPrice,
    this.discountPercent = 0,
    this.big = false,
  });

  final int price;
  final int finalPrice;
  final int discountPercent;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final discounted = finalPrice < price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (discounted)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                money(price),
                style: TextStyle(
                  fontSize: big ? 13 : 11.5,
                  color: Brand.muted,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              const SizedBox(width: 6),
              if (discountPercent > 0) DiscountBadge(discountPercent),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              money(finalPrice),
              style: TextStyle(
                fontSize: big ? 20 : 15,
                fontWeight: FontWeight.w800,
                color: Brand.ink,
              ),
            ),
            const SizedBox(width: 3),
            Text('تومان', style: TextStyle(fontSize: big ? 12 : 10.5, color: Brand.muted)),
          ],
        ),
      ],
    );
  }
}

class DiscountBadge extends StatelessWidget {
  const DiscountBadge(this.percent, {super.key});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: Brand.red, borderRadius: BorderRadius.circular(10)),
      child: Text(
        '٪${fa(percent)}',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(color: Brand.red.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: Brand.red),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: Brand.muted, height: 1.7)),
            ],
            if (action != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.onMore, this.icon});

  final String title;
  final VoidCallback? onMore;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, color: Brand.red, size: 22), const SizedBox(width: 6)],
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          ),
          if (onMore != null)
            TextButton(
              onPressed: onMore,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [Text('مشاهده همه'), Icon(Icons.chevron_left, size: 20)],
              ),
            ),
        ],
      ),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1D38A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, size: 20, color: Color(0xFF9A6B00)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'حالت آفلاین: محصولات ذخیره‌شده نمایش داده می‌شوند.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF6B4A00)),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('تلاش مجدد')),
        ],
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.qty,
    required this.onChanged,
    this.max,
    this.busy = false,
    this.compact = false,
  });

  final int qty;
  final int? max;
  final bool busy;
  final bool compact;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 32.0 : 40.0;
    final canAdd = max == null || qty < max!;
    return Container(
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3DCD9)),
        color: Colors.white,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.add, canAdd && !busy ? () => onChanged(qty + 1) : null, size),
          SizedBox(
            width: compact ? 28 : 36,
            child: Center(
              child: busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(fa(qty), style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.red)),
            ),
          ),
          _btn(qty <= 1 ? Icons.delete_outline : Icons.remove, busy ? null : () => onChanged(qty - 1), size),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback? onTap, double size) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.5, color: onTap == null ? Colors.black26 : Brand.red),
        ),
      );
}
