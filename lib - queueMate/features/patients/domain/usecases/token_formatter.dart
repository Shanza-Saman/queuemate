// Business rule for how a token looks: <devicePrefix>-<3-digit daily counter>
// e.g. A-001, A-002, B-001. Different phones have different prefixes, so
// tokens made offline on different phones can never collide.
class TokenFormatter {
  static String format(String prefix, int number) =>
      '$prefix-${number.toString().padLeft(3, '0')}';
}
