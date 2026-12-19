import 'ui.dart';

String categoryName(Map c) => '${c[isArabic ? 'nameAr' : 'nameEn']}';

const relations = ['HUSBAND', 'WIFE', 'SON', 'DAUGHTER', 'FATHER', 'MOTHER', 'BROTHER', 'SISTER'];

String relationName(Object? r) => switch (r) {
  'HUSBAND' => tr('زوج', 'Husband'),
  'WIFE' => tr('زوجة', 'Wife'),
  'SON' => tr('ابن', 'Son'),
  'DAUGHTER' => tr('ابنة', 'Daughter'),
  'FATHER' => tr('أب', 'Father'),
  'MOTHER' => tr('أم', 'Mother'),
  'BROTHER' => tr('أخ', 'Brother'),
  'SISTER' => tr('أخت', 'Sister'),
  _ => '$r',
};

const removalReasons = ['DEATH', 'SEPARATION', 'PHONE_CHANGE', 'OTHER'];

String removalReason(String r) => switch (r) {
  'DEATH' => tr('وفاة', 'Death'),
  'SEPARATION' => tr('انفصال', 'Separation'),
  'PHONE_CHANGE' => tr('تغيير رقم الهاتف', 'Phone change'),
  _ => tr('أخرى', 'Other'),
};

const reportReasons = ['NOT_HONORED', 'DIFFERENT', 'BAD_TREATMENT', 'OTHER'];

String reportReason(Object? r) => switch (r) {
  'NOT_HONORED' => tr('المحل لم يلتزم بالعرض', 'Offer not honoured'),
  'DIFFERENT' => tr('العرض منتهي أو مختلف', 'Offer ended or different'),
  'BAD_TREATMENT' => tr('سوء تعامل', 'Bad treatment'),
  _ => tr('أخرى', 'Other'),
};

String discountText(Object? type, Object? value, String currency) {
  final v = value is num && value == value.roundToDouble() ? value.toInt() : value;
  return switch (type) {
    'PERCENT' => iso('$v%'),
    'AMOUNT' => '${iso(v)} $currency',
    'BOGO' => iso('1+1'),
    _ => tr('مجاني', 'Free'),
  };
}
