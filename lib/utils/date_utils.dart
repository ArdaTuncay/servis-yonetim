String formatDateYmd(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String statusLabel(String status) {
  switch (status) {
    case 'picked_up':
      return 'Bindi';
    case 'not_picked_up':
      return 'Binmedi';
    case 'absent':
      return 'Devamsız';
    default:
      return status;
  }
}
