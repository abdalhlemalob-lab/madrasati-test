/// المساق. الرموز مطابقة لقيم جدول `tracks.code` في قاعدة البيانات.
enum Track {
  scientific('scientific', 'العلمي'),
  literary('literary', 'الأدبي');

  const Track(this.code, this.nameAr);

  final String code;
  final String nameAr;
}
