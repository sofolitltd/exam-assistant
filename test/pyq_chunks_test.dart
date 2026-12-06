import 'package:exam_assistant/features/bcs/data/bcs_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('runs are counted back from the newest paper', () {
    expect(pyqChunks([35, 36, 37, 38, 39, 40, 41, 42, 43, 44]), [
      [35, 36],
      [37, 38, 39, 40],
      [41, 42, 43, 44],
    ]);
    expect(pyqChunks([46, 44, 45]), [
      [44, 45, 46],
    ]);
    expect(pyqChunks([]), isEmpty);
  });
}
