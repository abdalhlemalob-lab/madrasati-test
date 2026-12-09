import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';

class _RankingData {
  const _RankingData(this.status, this.entries);
  final RankingStatus status;
  final List<RankingEntry> entries;
}

/// تبويب الترتيب: بطاقة ترتيبي، المنصة، ثم قائمة بحد أقصى 100 طالب بعدها.
/// يظهر الترتيب بعد انتهاء الدورة كلها (يقرره الخادم).
class RankingPage extends StatefulWidget {
  const RankingPage({super.key});

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  final _repo = StudentRepository();
  late Future<_RankingData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RankingData> _load() async {
    final status = await _repo.fetchRankingStatus();
    if (!status.isReady) return _RankingData(status, const []);
    final entries = await _repo.fetchRanking(limit: 103);
    return _RankingData(status, entries);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RankingData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return StateView(
            icon: Icons.wifi_off_rounded,
            title: 'تعذر تحميل الترتيب',
            message: arabicError(snap.error!),
            actionLabel: 'إعادة المحاولة',
            onAction: _reload,
          );
        }
        final data = snap.data!;
        if (!data.status.isReady) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              children: [
                SizedBox(
                  height: 420,
                  child: StateView(
                    icon: Icons.leaderboard_outlined,
                    title: 'الترتيب غير متاح بعد',
                    message: _waitingMessage(data.status.state),
                  ),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: _Board(status: data.status, entries: data.entries),
        );
      },
    );
  }

  String _waitingMessage(String state) {
    switch (state) {
      case 'no_track':
        return 'اختر مسارك أولاً لتظهر لك لوحة الترتيب.';
      case 'incomplete':
        return 'يظهر الترتيب بعد اكتمال نتائج امتحانات المواد السبع.';
      default:
        return 'يظهر الترتيب بعد انتهاء الدورة الامتحانية كلها.';
    }
  }
}

String _pct(double v) => '${v.toStringAsFixed(2)}%';
String _score(double v) =>
    '${v == v.roundToDouble() ? v.round() : v.toStringAsFixed(1)} / 700';

class _Board extends StatelessWidget {
  const _Board({required this.status, required this.entries});

  final RankingStatus status;
  final List<RankingEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = entries.take(3).toList();
    final rest = entries.skip(3).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(
          'الترتيب',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        _MyCard(status: status),
        const SizedBox(height: 20),
        Text(
          'لوحة الصدارة',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'الترتيب حسب النسبة النهائية بعد إكمال المواد السبع',
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
        ),
        const SizedBox(height: 14),
        if (top.isNotEmpty) _Podium(top: top),
        const SizedBox(height: 14),
        for (final e in rest) ...[
          _RankRow(entry: e),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _MyCard extends StatelessWidget {
  const _MyCard({required this.status});
  final RankingStatus status;

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFFD6D6D6);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.black, AppColors.charcoal],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ترتيبك النهائي',
            style: TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${status.rank ?? '-'}',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 52,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'من أصل ${status.total ?? '-'} طالباً',
                      style: const TextStyle(color: light, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    status.average == null ? '-' : _pct(status.average!),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status.totalScore == null ? '' : _score(status.totalScore!),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: light, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.name,
    required this.url,
    required this.size,
    this.dark = false,
  });

  final String name;
  final String? url;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '؟' : name.trim().characters.first;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? AppColors.white : AppColors.greyLight,
      ),
      alignment: Alignment.center,
      child: url == null
          ? Text(
              letter,
              style: TextStyle(
                fontSize: size * 0.4,
                fontWeight: FontWeight.w700,
                color: dark ? AppColors.black : AppColors.charcoal,
              ),
            )
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Text(
                letter,
                style: TextStyle(
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w700,
                  color: dark ? AppColors.black : AppColors.charcoal,
                ),
              ),
            ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.top});
  final List<RankingEntry> top;

  @override
  Widget build(BuildContext context) {
    // العرض كما في التصميم: الثاني يمين الأول، والثالث يساره (RTL: الأول في الوسط).
    final first = top[0];
    final second = top.length > 1 ? top[1] : null;
    final third = top.length > 2 ? top[2] : null;

    Widget slot(RankingEntry? e, {required bool big}) => Expanded(
          flex: big ? 115 : 100,
          child: e == null
              ? const SizedBox.shrink()
              : _PodiumCard(entry: e, big: big),
        );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        slot(second, big: false),
        const SizedBox(width: 10),
        slot(first, big: true),
        const SizedBox(width: 10),
        slot(third, big: false),
      ],
    );
  }
}

String _rankWord(int r) {
  switch (r) {
    case 1:
      return 'المركز الأول';
    case 2:
      return 'المركز الثاني';
    case 3:
      return 'المركز الثالث';
    default:
      return 'المركز $r';
  }
}

class _PodiumCard extends StatelessWidget {
  const _PodiumCard({required this.entry, required this.big});

  final RankingEntry entry;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final dark = big;
    final fg = dark ? AppColors.white : AppColors.black;
    final sub = dark ? const Color(0xFFD6D6D6) : AppColors.grey;
    return Container(
      padding: EdgeInsets.symmetric(vertical: big ? 16 : 14, horizontal: 8),
      decoration: BoxDecoration(
        color: dark ? AppColors.black : AppColors.white,
        borderRadius: BorderRadius.circular(big ? 20 : 18),
        border: dark ? null : Border.all(color: const Color(0xFFEDEDED)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _rankWord(entry.rank),
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: sub),
          ),
          const SizedBox(height: 8),
          _Avatar(
            name: entry.name,
            url: entry.avatarUrl,
            size: big ? 54 : 46,
            dark: dark,
          ),
          const SizedBox(height: 8),
          Text(
            entry.name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: big ? 14 : 13,
                fontWeight: FontWeight.w700,
                color: fg),
          ),
          if (entry.elective != null) ...[
            const SizedBox(height: 2),
            Text(
              entry.elective!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: sub),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _pct(entry.average),
            textDirection: TextDirection.ltr,
            style: TextStyle(
                fontSize: big ? 18 : 15,
                fontWeight: FontWeight.w800,
                color: fg),
          ),
          Text(
            _score(entry.totalScore),
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 11, color: sub),
          ),
          if (entry.isMe) ...[
            const SizedBox(height: 6),
            Text('أنت',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
          ],
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.entry});
  final RankingEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = entry.isMe;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: me ? AppColors.greyLight : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: me ? AppColors.black : const Color(0xFFEDEDED),
          width: me ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '${entry.rank}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          _Avatar(name: entry.name, url: entry.avatarUrl, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  me ? '${entry.name} (أنت)' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (entry.elective != null)
                  Text(
                    entry.elective!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _pct(entry.average),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800),
              ),
              Text(
                _score(entry.totalScore),
                textDirection: TextDirection.ltr,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.grey),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
