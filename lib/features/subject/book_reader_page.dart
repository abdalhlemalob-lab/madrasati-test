import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';

/// قارئ الكتاب (PDF): يُحمَّل الملف من الحاوية الخاصة ثم يُعرض مع التكبير بالقرص.
class BookReaderPage extends StatefulWidget {
  const BookReaderPage({super.key, required this.book});

  final BookItem book;

  @override
  State<BookReaderPage> createState() => _BookReaderPageState();
}

class _BookReaderPageState extends State<BookReaderPage> {
  final _repo = StudentRepository();
  PdfControllerPinch? _controller;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await _repo.downloadBook(widget.book.storagePath);
      if (!mounted) return;
      final controller = PdfControllerPinch(
        document: PdfDocument.openData(bytes),
      );
      setState(() {
        _controller?.dispose();
        _controller = controller;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e;
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(title: Text(widget.book.title)),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('جارٍ تحميل الكتاب...'),
                  ],
                ),
              )
            : (_error != null || controller == null)
                ? StateView(
                    icon: Icons.picture_as_pdf_outlined,
                    title: 'تعذر فتح الكتاب',
                    message:
                        'تحقق من الاتصال وحاول مرة أخرى.\n\n[تشخيص] $_error',
                    actionLabel: 'إعادة المحاولة',
                    onAction: _retry,
                  )
                : Column(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: PdfViewPinch(controller: controller),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        color: AppColors.greyLight,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        child: PdfPageNumber(
                          controller: controller,
                          builder: (_, loadingState, page, pagesCount) => Text(
                            'صفحة $page من ${pagesCount ?? 0}',
                            style: const TextStyle(
                              color: AppColors.charcoal,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
