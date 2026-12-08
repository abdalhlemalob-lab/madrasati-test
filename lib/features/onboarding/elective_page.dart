import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../data/repositories/student_repository.dart';

/// اختيار المادة الاختيارية. تُقفل فور التأكيد، وتُمتحن في اليوم السابع.
class ElectivePage extends StatefulWidget {
  const ElectivePage({super.key});

  @override
  State<ElectivePage> createState() => _ElectivePageState();
}

class _ElectivePageState extends State<ElectivePage> {
  final _repo = StudentRepository();
  late Future<List<ElectiveOption>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ElectiveOption>> _load() async {
    final trackId = await _repo.fetchSelectedTrackId();
    if (trackId == null) throw StateError('track_not_confirmed');
    return _repo.fetchElectives(trackId);
  }

  Future<void> _confirm(ElectiveOption option) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد المادة الاختيارية'),
        content: Text(
          'ستكون ${option.nameAr} مادتك الاختيارية، '
          'ولا يمكن تغييرها بعد التأكيد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await _repo.confirmElective(option.trackSubjectId);
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(arabicError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المادة الاختيارية')),
      body: SafeArea(
        child: FutureBuilder<List<ElectiveOption>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(arabicError(snap.error!), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() => _future = _load()),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              );
            }
            final options = snap.data!;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'المادة الاختيارية تُمتحن في اليوم السابع، وتُقفل فور التأكيد.',
                  style: TextStyle(color: AppColors.grey, height: 1.7),
                ),
                const SizedBox(height: 16),
                for (final o in options)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      title: Text(o.nameAr),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: _busy ? null : () => _confirm(o),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
