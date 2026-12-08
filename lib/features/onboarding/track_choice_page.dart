import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../data/models/track.dart';
import '../../data/repositories/student_repository.dart';

/// اختيار المساق. بعد التأكيد تنتقل البوابة إلى اختيار المادة الاختيارية.
class TrackChoicePage extends StatefulWidget {
  const TrackChoicePage({super.key});

  @override
  State<TrackChoicePage> createState() => _TrackChoicePageState();
}

class _TrackChoicePageState extends State<TrackChoicePage> {
  final _repo = StudentRepository();
  bool _busy = false;

  Future<void> _select(Track track) async {
    setState(() => _busy = true);
    try {
      final tracks = await _repo.fetchTracks();
      final match = tracks.firstWhere((t) => t.code == track.code);
      await _repo.confirmTrack(match.id);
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
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
          child: Column(
            children: [
              // TODO: إضافة شعار مدرستي بعد ضغطه ووضعه في assets/images.
              const Icon(
                Icons.school_rounded,
                size: 120,
                color: AppColors.black,
              ),
              const SizedBox(height: 24),
              Text(
                'مرحباً بك',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'اختر مساقك',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.grey,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'اختر بعناية، فالمساق لا يُغيَّر بعد بدء أول امتحان.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.grey,
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: _TrackCard(
                      track: Track.literary,
                      icon: Icons.menu_book_rounded,
                      onTap: _busy ? null : () => _select(Track.literary),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _TrackCard(
                      track: Track.scientific,
                      icon: Icons.science_outlined,
                      onTap: _busy ? null : () => _select(Track.scientific),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.track,
    required this.icon,
    required this.onTap,
  });

  final Track track;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'المساق ${track.nameAr}',
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            height: 190,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.grey.withAlpha(60)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 22,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 72, color: AppColors.charcoal),
                const SizedBox(height: 18),
                Text(
                  track.nameAr,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
