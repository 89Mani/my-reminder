import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';

/// Header card with the real-time clock and today's date.
class LiveClockCard extends StatefulWidget {
  const LiveClockCard({super.key});

  @override
  State<LiveClockCard> createState() => _LiveClockCardState();
}

class _LiveClockCardState extends State<LiveClockCard> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _greeting {
    final h = _now.hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h24 = store.use24h;
    final text = formatMinutes(_now.hour * 60 + _now.minute, h24: h24);
    final parts = text.split(' ');
    final hm = parts.first;
    final suffix = parts.length > 1 ? parts[1] : '';
    final secs = _now.second.toString().padLeft(2, '0');
    const onCard = Colors.white;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, Color.lerp(scheme.primary, const Color(0xFF7C3AED), 0.55)!],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withAlpha(60),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny_outlined, size: 18, color: onCard.withAlpha(220)),
              const SizedBox(width: 6),
              Text(_greeting,
                  style: TextStyle(color: onCard.withAlpha(230), fontSize: 15, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                hm,
                style: const TextStyle(
                  color: onCard,
                  fontSize: 56,
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(':$secs',
                        style: TextStyle(
                          color: onCard.withAlpha(235),
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )),
                    if (suffix.isNotEmpty)
                      Text(suffix,
                          style: TextStyle(
                              color: onCard.withAlpha(235), fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatLongDate(_now),
            style: TextStyle(color: onCard.withAlpha(240), fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
