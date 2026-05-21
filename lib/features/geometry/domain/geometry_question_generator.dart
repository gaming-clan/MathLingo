import 'dart:math' as math;

import '../../../models/geometry_question.dart';
import '../../../models/geometry_shape.dart';

class GeometryQuestionGenerator {
  const GeometryQuestionGenerator();
  static const double _schoolPi = 3.14;

  static double _roundToOneDecimal(double value) {
    return double.parse(value.toStringAsFixed(1));
  }

  GeometryQuestion generate(math.Random random) {
    final shape =
        GeometryShape.values[random.nextInt(GeometryShape.values.length)];
    late int width;
    late int height;
    late double answer;
    late String prompt;
    late String measurement;
    late GeometryCalculationType calculationType;

    switch (shape) {
      case GeometryShape.rectangle:
        width = random.nextInt(7) + 3;
        height = random.nextInt(6) + 2;
        if (random.nextBool()) {
          calculationType = GeometryCalculationType.area;
          answer = (width * height).toDouble();
          prompt = 'Sa është sipërfaqja e drejtkëndëshit?';
        } else {
          calculationType = GeometryCalculationType.perimeter;
          answer = (2 * (width + height)).toDouble();
          prompt = 'Sa është perimetri i drejtkëndëshit?';
        }
        measurement = 'gjerësi $width, lartësi $height';
      case GeometryShape.triangle:
        // Pedagogjikisht përdorim bazë + lartësi për formulën S = (b * h) / 2.
        width = (random.nextInt(5) + 2) * 2;
        height = random.nextInt(5) + 2;
        calculationType = GeometryCalculationType.area;
        answer = (width * height / 2).toDouble();
        prompt = 'Sa është sipërfaqja e trekëndëshit?';
        measurement = 'bazë $width, lartësi $height';
      case GeometryShape.square:
        width = random.nextInt(8) + 3;
        height = width;
        if (random.nextBool()) {
          calculationType = GeometryCalculationType.area;
          answer = (width * width).toDouble();
          prompt = 'Sa është sipërfaqja e katrorit?';
        } else {
          calculationType = GeometryCalculationType.perimeter;
          answer = (width * 4).toDouble();
          prompt = 'Sa është perimetri i katrorit?';
        }
        measurement = 'brinja $width';
      case GeometryShape.circle:
        width = random.nextInt(7) + 2; // radius
        height = width;
        calculationType =
            random.nextBool()
                ? GeometryCalculationType.perimeter
                : GeometryCalculationType.area;
        if (calculationType == GeometryCalculationType.perimeter) {
          answer = _roundToOneDecimal(2 * _schoolPi * width);
          prompt = 'Sa është perimetri i rrethit?';
        } else {
          answer = _roundToOneDecimal(_schoolPi * math.pow(width, 2));
          prompt = 'Sa është sipërfaqja e rrethit?';
        }
        measurement = 'rrezja $width';
      case GeometryShape.parallelogram:
        width = random.nextInt(8) + 3; // base
        height = random.nextInt(6) + 2; // height
        calculationType = GeometryCalculationType.area;
        answer = (width * height).toDouble();
        prompt = 'Sa është sipërfaqja e paralelogramit?';
        measurement = 'bazë $width, lartësi $height';
    }

    if (width <= 0 || height <= 0) {
      throw StateError('Invalid geometry dimensions generated');
    }

    return GeometryQuestion(
      shape: shape,
      calculationType: calculationType,
      prompt: prompt,
      measurement: measurement,
      answer: answer,
      options: generateOptions(answer, random),
      width: width,
      height: height,
    );
  }

  List<double> generateOptions(double correctAnswer, math.Random random) {
    final options = <double>{correctAnswer};
    var attempts = 0;
    while (options.length < 4) {
      attempts++;
      var offset = (random.nextInt(14) - 7).toDouble();
      if (offset == 0) {
        offset = 2.0;
      }
      final wrongAnswer = _roundToOneDecimal(correctAnswer + offset);
      if (wrongAnswer > 0) {
        options.add(wrongAnswer);
      }

      // Për përgjigje shumë të vogla, offset-et negative mund të dështojnë shpesh;
      // përdor fallback progresiv pozitiv për të garantuar 4 opsione.
      if (attempts > 32) {
        break;
      }
    }

    var fallbackOffset = 1.0;
    while (options.length < 4) {
      final fallbackOption = _roundToOneDecimal(correctAnswer + fallbackOffset);
      if (fallbackOption > 0) {
        options.add(fallbackOption);
      }
      fallbackOffset += 1.0;
    }
    return options.toList()..shuffle(random);
  }
}
