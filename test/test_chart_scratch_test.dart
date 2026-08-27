import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/services/chart_image_generator.dart';
import 'package:flutter_app/data/rto_profile_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('generate chart', () async {
    final chart = ChartInputData(
      title: 'CXMT ISSG #1호기 PM 간 RTO Matching_Pyro1~5번 Measured설정',
      xValues: RtoProfileData.xValues,
      series: {
        'Reference': List<double?>.from(RtoProfileData.reference),
        'PM1': List<double?>.from(RtoProfileData.reference),
        'PM2': List<double?>.from(RtoProfileData.reference),
        'PM3': List<double?>.from(RtoProfileData.reference),
      },
      tolUpper: List<double?>.from(RtoProfileData.upperLimit),
      tolLower: List<double?>.from(RtoProfileData.lowerLimit),
    );
    final bytes = await ChartImageGenerator.generatePng(chart);
    File('/tmp/generated_chart.png').writeAsBytesSync(bytes);
  });
}
