/// Saat diliminden bağımsız yerel takvim günü (`YYYY-MM-DD`).
class LocalDay implements Comparable<LocalDay> {
  const LocalDay(this.year, this.month, this.day);

  factory LocalDay.fromDateTime(DateTime dt) =>
      LocalDay(dt.year, dt.month, dt.day);

  factory LocalDay.parse(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) {
      throw FormatException('Geçersiz yerel gün: $iso');
    }
    return LocalDay(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  final int year;
  final int month;
  final int day;

  String get iso =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  DateTime get _asUtcMidnight => DateTime.utc(year, month, day);

  /// İki takvim günü arasındaki gün farkı (`this - other`).
  int differenceInDays(LocalDay other) =>
      _asUtcMidnight.difference(other._asUtcMidnight).inDays;

  LocalDay addDays(int days) {
    final d = _asUtcMidnight.add(Duration(days: days));
    return LocalDay(d.year, d.month, d.day);
  }

  @override
  int compareTo(LocalDay other) => _asUtcMidnight.compareTo(other._asUtcMidnight);

  bool operator <(LocalDay other) => compareTo(other) < 0;
  bool operator >(LocalDay other) => compareTo(other) > 0;
  bool operator <=(LocalDay other) => compareTo(other) <= 0;
  bool operator >=(LocalDay other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is LocalDay &&
      year == other.year &&
      month == other.month &&
      day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;
}
