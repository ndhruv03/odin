class ScreenRedactor {
  ScreenRedactor._();

  static final RegExp _otp = RegExp(r'\b\d{4,8}\b');
  static final RegExp _cardLike = RegExp(r'\b(?:\d[ -]*?){13,19}\b');
  static final RegExp _passwordLabel = RegExp(
    r'(password|passcode|pin|otp|cvv|secret)',
    caseSensitive: false,
  );

  static String redact(String input) {
    var output = input.replaceAll(_cardLike, '[redacted-number]');
    if (_passwordLabel.hasMatch(input) ||
        RegExp(r'(code|verif|2fa|one[- ]time)', caseSensitive: false)
            .hasMatch(input)) {
      output = output.replaceAll(_otp, '[redacted-code]');
    }
    return output;
  }

  static bool looksSensitiveLabel(String text) => _passwordLabel.hasMatch(text);

  static String redactNodeText({
    required String text,
    required bool isPassword,
    String contentDescription = '',
  }) {
    if (isPassword ||
        looksSensitiveLabel(text) ||
        looksSensitiveLabel(contentDescription)) {
      return '[password hidden]';
    }
    return redact(text);
  }
}
