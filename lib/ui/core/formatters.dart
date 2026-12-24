import 'package:intl/intl.dart';

final _vndFormat = NumberFormat('#,##0', 'en_US');

String formatVnd(int amountVnd) {
  final sign = amountVnd < 0 ? '-' : '';
  final formatted = _vndFormat.format(amountVnd.abs()).replaceAll(',', '.');
  return '$sign$formattedđ';
}

String formatDistanceKm(double km) => '${km.toStringAsFixed(1)} km';

String formatEta(int minutes) => '$minutes phút';

