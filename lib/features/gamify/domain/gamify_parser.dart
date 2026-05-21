enum GamifyOperator { addition, subtraction, multiplication, division }

class ParsedGamifyExpression {
  const ParsedGamifyExpression({
    required this.left,
    required this.right,
    required this.operator,
  });

  final int left;
  final int right;
  final GamifyOperator operator;
}

class GamifyParser {
  const GamifyParser._();

  static final RegExp _expressionRegex = RegExp(
    r'^([+-]?\d+)\s*([\+\-\*\/×x÷]|~\/)\s*([+-]?\d+)$',
  );

  static String normalize(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll('zgjidh', '')
        .replaceAll('llogarit', '')
        .replaceAll('sa është', '')
        .replaceAll('janë', '')
        .replaceAll('?', '')
        .replaceAll('=', '')
        // a2 -> a^2 (only where trailing digit follows a letter/closing paren)
        // Përjashto 'x' që të mos prishet shumëzimi pa hapësira (p.sh. 10x2).
        .replaceAllMapped(
          RegExp(r'([a-wy-z\)])(\d+)'),
          (m) => '${m.group(1)}^${m.group(2)}',
        )
        .replaceAllMapped(
          RegExp(r'\s+'),
          (m) => ' ',
        )
        .trim();

    if (!_hasBalancedBrackets(cleaned)) {
      return '';
    }

    var normalized = cleaned;
    normalized = _stripOuterBrackets(normalized);

    // Lejo forma si (12) + (-5) duke hequr kllapat vetëm rreth numrave.
    while (true) {
      final updated = normalized.replaceAllMapped(
        RegExp(r'\(([+-]?\d+)\)'),
        (m) => m.group(1)!,
      );
      if (updated == normalized) {
        break;
      }
      normalized = updated;
    }

    return normalized.trim();
  }

  static ParsedGamifyExpression? parse(String input) {
    final text = normalize(input);
    if (text.isEmpty) {
      return null;
    }

    final match = _expressionRegex.firstMatch(text);
    if (match == null) {
      return null;
    }

    final left = int.parse(match.group(1)!);
    final token = match.group(2)!;
    final right = int.parse(match.group(3)!);
    final op = _operatorFromToken(token);

    if (op == GamifyOperator.division && right == 0) {
      throw UnsupportedError('Division by zero');
    }

    return ParsedGamifyExpression(left: left, right: right, operator: op);
  }

  static GamifyOperator _operatorFromToken(String token) {
    switch (token) {
      case '+':
        return GamifyOperator.addition;
      case '-':
        return GamifyOperator.subtraction;
      case '*':
      case '×':
      case 'x':
        return GamifyOperator.multiplication;
      case '/':
      case '÷':
      case '~/':
        return GamifyOperator.division;
      default:
        throw UnsupportedError('Operator i panjohur: $token');
    }
  }

  static String _stripOuterBrackets(String text) {
    var current = text.trim();
    while (current.startsWith('(') && current.endsWith(')')) {
      final inner = current.substring(1, current.length - 1).trim();
      if (_hasBalancedBrackets(inner)) {
        current = inner;
      } else {
        break;
      }
    }
    return current;
  }

  static bool _hasBalancedBrackets(String text) {
    var depth = 0;
    for (final rune in text.runes) {
      if (rune == '('.codeUnitAt(0)) {
        depth++;
      } else if (rune == ')'.codeUnitAt(0)) {
        depth--;
        if (depth < 0) {
          return false;
        }
      }
    }
    return depth == 0;
  }
}
