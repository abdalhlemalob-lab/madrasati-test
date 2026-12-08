import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';
import 'book_reader_page.dart';

/// كتب المادة. الضغط على كتاب يفتح قارئ PDF.
class BooksPage extends StatefulWidget {
  const BooksPage({super.key, required this.subject});

  final HomeSubject subject;

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  final _repo = StudentRepository();
  late Future<List<BookItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.fetchBooks(widget.subject.subjectId);
  }

  void _reload() => setState(
        () => _future = _repo.fetchBooks(widget.subject.subjectId),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('كتب ${widget.subject.nameAr}')),
      body: SafeArea(
        child: FutureBuilder<List<BookItem>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الكتب',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final books = snap.data!;
            if (books.isEmpty) {
              return const StateView(
                icon: Icons.menu_book_outlined,
                title: 'سيتم رفع الكتب قريباً',
                message: 'ستظهر كتب المادة هنا بعد اعتمادها.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: books.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final book = books[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BookReaderPage(book: book),
                    ),
                  ),
                  child: SoftCard(
                    child: Row(
                      children: [
                        const Icon(Icons.picture_as_pdf_outlined,
                            size: 28, color: AppColors.charcoal),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            book.title,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Icon(Icons.chevron_left, color: AppColors.grey),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
