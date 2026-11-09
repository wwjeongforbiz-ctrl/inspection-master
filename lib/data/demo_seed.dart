import 'dart:convert';
import 'dart:math';

import '../models/inspection_result.dart';
import '../services/chart_image_generator.dart';
import '../utils/rto_chart_title.dart';
import 'rto_profile_data.dart';

/// 데모/보고용 완결 세션 자동 채움 로직.
///
/// 제조 현장에서 실제로 데이터를 가장 자주 입력하는 항목(외관검사, Pressure
/// Control, He Leak, Gas Flow, MFC S/N, Heater/Clamp Ring 측정, PCW/GN2,
/// TM/Robot S/N 등)은 각 항목의 실제 Spec 범위에 맞는 사실적인 값으로
/// 우선적으로 직접 채우고, 나머지 저빈도 관리성 체크 항목(SW 설정, K-Maglev
/// 세부 파라미터 등)은 일반화된 규칙 기반 자동 채움으로 처리하여 전체 62개
/// 항목이 하나도 비어있지 않게 완성한다. OK/NG/N-A 판정이 골고루 섞이도록
/// 의도적으로 분포시켜, "경우의 수"가 모두 반영된 보고용 데모 세션을
/// 만드는 것이 목적이다.
class DemoSeed {
  static Future<void> fillFullDemo(
    InspectionSession session, {
    int seed = 42,
  }) async {
    final rng = Random(seed);

    // ---- 1) 제조 현장 실사용 빈도가 높은 우선순위 항목: 손수 현실적인 값 지정 ----
    final priorityFillers = <String, void Function(InspectionItemResult)>{
      'rtp_1_1_sticker': _fillStickerOk,
      'rtp_1_2_imark': _fillImarkMixed,
      'rtp_1_3_cover': _fillCoverOk,
      'rtp_1_4_paint': _fillPaintOk,
      'rtp_1_5_label': _fillLabelMixed,
      'rtp_1_6_cable': _fillCableOk,
      'rtp_1_7_processkit': _fillProcessKitMixed,
      'rtp_1_10_lamp': _fillLampNg,
      'rtp_2_1_pressure': _fillPressureControl,
      'rtp_2_2_heleak': _fillHeLeakMixed,
      'rtp_2_3_pmgasboxleak': _fillPmGasBoxLeak,
      'rtp_2_5_gasflow': _fillGasFlow,
      'rtp_2_6_mfc_sn': _fillMfcSn,
      'rtp_2_7_pcw_gn2': _fillPcwGn2,
      'rtp_2_22_tm_robot_sn': _fillTmRobotSn,
      'rtp_2_23_loadport': _fillLoadPort,
      'rtp_4_1_cold_cycle': _fillColdCycleTest,
      'rtp_4_2_hot_cycle': _fillHotCycleTest,
      'rtp_4_3_rto_profile': _fillRtoProfile,
    };

    for (final item in session.items) {
      final priority = priorityFillers[item.templateId];
      if (priority != null) {
        priority(item);
      } else {
        _fillGeneric(item, rng);
      }
      item.completed = true;
    }

    // 측정(measurement) 타입 항목 (Heater Block / Clamp Ring 등) 처리
    for (final item in session.items) {
      if (item.typeStr != 'measurement') continue;
      if (item.templateId == 'rtp_1_8_heaterblock') {
        _fillHeaterBlock(item);
        item.completed = true;
      } else if (item.templateId == 'rtp_1_9_clampring') {
        _fillClampRingMeasurement(item);
        item.completed = true;
      }
    }

    // RTO Profile 그래프: 실제 엑셀 원본 데이터(X축/Reference/상한/하한)에
    // 현실적인 PM1/PM2/PM3 실측값을 반영해 앱이 직접 그래프 이미지를 그려서
    // 데모 세션에도 "그래프 값 입력→이미지 생성" 기능이 그대로 반영되도록 한다.
    for (final item in session.items) {
      if (item.templateId != 'rtp_4_3_rto_profile') continue;
      await _fillRtoProfileGraph(session, item);
    }
  }

  static Future<void> _fillRtoProfileGraph(
    InspectionSession session,
    InspectionItemResult item,
  ) async {
    for (final row in item.tableRows) {
      if (!row.graphInput) continue;
      final n = RtoProfileData.pointCount;
      final rngLocal = Random(7);
      // Reference 곡선에 아주 약간의 현실적인 편차(± 0.3Å 이내)를 더해
      // PM1/PM2/PM3 실측값을 생성한다(전 포인트 Spec 상하한 이내).
      List<double> jitter(double scale) => List.generate(
        n,
        (i) =>
            RtoProfileData.reference[i] +
            (rngLocal.nextDouble() - 0.5) * scale,
      );
      // 요청: 제목 맨 앞 3단어(고객사/공정명/호기명)는 세션 정보로부터 동적
      // 생성한다(하드코딩 금지). 데모 데이터이므로 "Pyro1~5번"/"Measured"는
      // 대표 예시값을 그대로 사용한다.
      const suffix1 = 'Pyro1~5번';
      const suffix2 = 'Measured';
      final chart = ChartInputData(
        title: buildRtoProfileTitle(session, suffix1, suffix2),
        xValues: RtoProfileData.xValues,
        series: {
          'Reference': List<double?>.from(RtoProfileData.reference),
          'PM1': jitter(0.5),
          'PM2': jitter(0.6),
          'PM3': jitter(0.5),
        },
        tolUpper: List<double?>.from(RtoProfileData.upperLimit),
        tolLower: List<double?>.from(RtoProfileData.lowerLimit),
        titleSuffix1: suffix1,
        titleSuffix2: suffix2,
      );
      final dataUrl = await ChartImageGenerator.generateDataUrl(chart);
      row.referenceImageUrls = [dataUrl];
      row.chartDataJson = jsonEncode(chart.toJson());
    }
  }

  // ---------------- 우선순위 항목: 사실적인 손수 채움 ----------------

  static void _setOkNgAll(InspectionItemResult item, JudgeResult r) {
    for (final row in item.tableRows) {
      for (final c in row.cells) {
        c.judge = r;
      }
    }
  }

  static void _fillStickerOk(InspectionItemResult item) {
    // 1.1 Sticker 부착 확인 - 전체 정상 부착
    _setOkNgAll(item, JudgeResult.ok);
  }

  static void _fillImarkMixed(InspectionItemResult item) {
    // 1.2 I-Mark 확인 - Gas Line 볼트 체결 불량 1건 NG 발생 (실무에서 흔한 케이스)
    for (final row in item.tableRows) {
      final ng = row.label == 'Gas Line';
      for (final c in row.cells) {
        c.judge = ng ? JudgeResult.ng : JudgeResult.ok;
      }
      if (ng) {
        row.ngCauses = ['이상 있음'];
        row.ngDetail = 'Gas Line 고정 Bolt 1개소 체결 풀림 확인, 재체결 후 토크렌치로 재점검 완료';
      }
    }
  }

  static void _fillCoverOk(InspectionItemResult item) {
    _setOkNgAll(item, JudgeResult.ok);
  }

  static void _fillPaintOk(InspectionItemResult item) {
    _setOkNgAll(item, JudgeResult.ok);
  }

  static void _fillLabelMixed(InspectionItemResult item) {
    // 1.5 표시 Label 부착 확인 - Fan 라벨 탈락 NG 1건
    for (final row in item.tableRows) {
      final ng = row.label.contains('Fan');
      for (final c in row.cells) {
        c.judge = ng ? JudgeResult.ng : JudgeResult.ok;
      }
      if (ng) {
        row.ngCauses = ['이상 있음'];
        row.ngDetail = 'Fan 동작 표시 Sticker 탈락됨. 신규 Sticker 재부착 완료.';
      }
    }
  }

  static void _fillCableOk(InspectionItemResult item) {
    _setOkNgAll(item, JudgeResult.ok);
  }

  static void _fillProcessKitMixed(InspectionItemResult item) {
    // 1.7 Process Kit 육안 확인 - Quartz Cover 오염으로 NG
    for (final row in item.tableRows) {
      final ng = row.label == 'Quartz Cover';
      for (final c in row.cells) {
        c.judge = ng ? JudgeResult.ng : JudgeResult.ok;
      }
      if (ng) {
        row.ngCauses = ['이상 있음'];
        row.ngDetail = 'Quartz Cover 표면 백색 오염물 부착 확인. 세정 후 재검사 필요, 세정 완료 및 재검 OK.';
      }
    }
  }

  static void _fillHeaterBlock(InspectionItemResult item) {
    // 1.8 Heater Block 가공 측정 (12점, Spec 15.75~15.80mm) - 실제 CMM 측정
    // 결과지(원본 문서 p.13, PM1/PM2/PM3 각 CMM 측정결과지)의 12개 포인트
    // 실측값을 그대로 반영 (원본 데이터와 100% 동일).
    const pm1Values = [
      15.760, 15.765, 15.759, 15.750, 15.755, 15.768,
      15.759, 15.756, 15.754, 15.757, 15.759, 15.756,
    ];
    const pm2Values = [
      15.790, 15.782, 15.774, 15.775, 15.780, 15.783,
      15.784, 15.775, 15.765, 15.771, 15.775, 15.785,
    ];
    const pm3Values = [
      15.782, 15.776, 15.771, 15.776, 15.785, 15.785,
      15.776, 15.774, 15.768, 15.772, 15.782, 15.786,
    ];
    for (final tab in item.measurementTabs) {
      final values = tab.tabName == 'PM1'
          ? pm1Values
          : tab.tabName == 'PM2'
          ? pm2Values
          : pm3Values;
      for (var i = 0; i < tab.values.length; i++) {
        final v = i < values.length ? values[i] : values[i % values.length];
        tab.values[i] = double.parse(v.toStringAsFixed(3));
      }
    }
  }

  static void _fillLampNg(InspectionItemResult item) {
    // 1.10 Lamp 진공 포장 - 실제 크래시 버그 재현/검증에 사용된 대표 NG 사례를
    // 그대로 보고용 데모에도 반영 (진공 포장 파손 확인). PM1/PM2/PM3 전체 컬럼을
    // 채워야 화면상 미기입 칸이 남지 않으므로 모든 셀에 동일하게 적용.
    for (final row in item.tableRows) {
      for (final c in row.cells) {
        c.judge = JudgeResult.ng;
      }
      row.ngCauses = ['이상 있음'];
      row.ngDetail = '진공 포장 비닐 1개소 파손 확인 (운송 중 충격 추정). 방습제 상태 양호, 재포장 후 출하 예정.';
    }
  }

  static void _fillPressureControl(InspectionItemResult item) {
    // 2.1 Pressure Control Test - 대체로 Spec 이내, CH Base Pressure만 살짝 초과.
    // PM1/PM2/PM3 전체 컬럼에 동일 계열 값(약간의 편차 포함)을 채운다.
    final specs = <String, double>{
      'Foreline Pressure': 7.20e-3, // <9.00e-3
      '5 Torr': 5.02,
      '10 Torr': 9.97,
      '760 Torr': 760.04,
      'CH Base Pressure': 16.2, // Spec <15 -> NG
      'Heater Base Pressure': 0.12,
    };
    for (final row in item.tableRows) {
      final base = specs[row.label];
      if (base == null) continue;
      for (var ci = 0; ci < row.cells.length; ci++) {
        final v = double.parse((base * (1 + ci * 0.002)).toStringAsFixed(6));
        row.cells[ci].numberValue = v;
        row.cells[ci].numberRawText = v.toString();
      }
    }
  }

  static void _fillHeLeakMixed(InspectionItemResult item) {
    // 2.2 He Leak Check - Gas Box NG 1건 (실무에서 재작업이 잦은 항목)
    for (final row in item.tableRows) {
      final ng = row.label == 'Gas Box';
      for (final c in row.cells) {
        c.judge = ng ? JudgeResult.ng : JudgeResult.ok;
      }
      if (ng) {
        row.ngCauses = ['이상 있음'];
        row.ngDetail = 'Gas Box VCR 피팅부 He Leak 검출 (1.2e-9 atm·cc/sec). 피팅 재체결 후 재검 완료(합격).';
      }
    }
  }

  static void _fillPmGasBoxLeak(InspectionItemResult item) {
    // 2.3 PM & Gas Box Leak Check, columns: PM1/PM2/PM3.
    // 'Heater (Vac)'/'Chamber (Vac)'/'Chamber (ATM)'는 실제 수치 Spec(min/max)이
    // 있어 NG 판정이 가능하지만, Gas 계열 행들은 원본 문서상 'CH Leak Rate 대비'
    // 상대 판정이라 수치 Spec이 없어 항상 OK로 표시된다(설계상 정상 동작).
    // 그중 실제 Spec이 있는 'Chamber (Vac)' 행의 PM3 컬럼 하나만 규격을 살짝
    // 초과시켜 NG 사례를 확보한다.
    final rng = Random(7);
    for (final row in item.tableRows) {
      final max = row.specMax;
      final min = row.specMin;
      for (var ci = 0; ci < row.cells.length; ci++) {
        final isNgTarget = row.label == 'Chamber (Vac)' && ci == 2; // PM3
        double v;
        if (isNgTarget && max != null) {
          v = max * 1.35; // 규격 초과 (NG)
        } else if (max != null) {
          v = max * (0.3 + rng.nextDouble() * 0.35); // 여유 있게 이내
        } else if (min != null) {
          v = min * (1.1 + rng.nextDouble() * 0.3);
        } else {
          v = 0.3 + rng.nextDouble() * 0.8;
        }
        row.cells[ci].numberValue = double.parse(v.toStringAsFixed(3));
        row.cells[ci].numberRawText = row.cells[ci].numberValue.toString();
      }
    }
  }

  static void _fillGasFlow(InspectionItemResult item) {
    // 2.5 Gas Flow Test - 컬럼별 개별 Spec(0%/50%/100%) 대비 대부분 정상,
    // O2(3SLM) 100% 구간만 살짝 초과하여 NG 사례 반영
    for (final row in item.tableRows) {
      for (var ci = 0; ci < row.cells.length; ci++) {
        final min = row.specMinFor(ci);
        final max = row.specMaxFor(ci);
        double v;
        final isNgTarget = row.label == 'O2 (3SLM)' && ci == 8; // PM3 100%
        if (isNgTarget && max != null) {
          v = max * 1.08; // 규격 초과
        } else if (min != null && max != null) {
          v = (min + max) / 2; // 중간값 (안정적으로 Spec 이내)
        } else {
          v = 0;
        }
        row.cells[ci].numberValue = double.parse(v.toStringAsFixed(3));
        row.cells[ci].numberRawText = row.cells[ci].numberValue.toString();
      }
    }
  }

  static void _fillMfcSn(InspectionItemResult item) {
    var idx = 1;
    for (final row in item.tableRows) {
      final cell = row.cells[0];
      if (row.makerPnSn) {
        cell.makerValue = 'MKS';
        cell.pnValue = 'GE50A-CN2AV';
        cell.snValue = 'MFC${(2024000 + idx).toString()}';
        idx++;
      } else {
        cell.textValue = 'MKS / GE50A-CN2AV / MFC${(2024000 + idx).toString()}';
        idx++;
      }
    }
  }

  static void _fillPcwGn2(InspectionItemResult item) {
    // PM1/PM2/PM3 전체 컬럼을 채우되 약간의 편차를 부여해 실측처럼 보이게 함.
    final values = <String, double>{
      'Heat': 42.0,
      'Chamber Wall': 22.0,
      'Base Plate': 15.5,
      'GN2': 5.2,
    };
    for (final row in item.tableRows) {
      final base = values[row.label];
      if (base == null) continue;
      for (var ci = 0; ci < row.cells.length; ci++) {
        final v = double.parse((base + ci * 0.15).toStringAsFixed(2));
        row.cells[ci].numberValue = v;
        row.cells[ci].numberRawText = v.toString();
      }
    }
  }

  static void _fillTmRobotSn(InspectionItemResult item) {
    final snMap = <String, String>{
      'EFEM Serial Number(Brooks)': 'BRK-EFEM-88231',
      'TM Serial Number(Brooks)': 'BRK-TM-77120',
      'ATM Robot Serial Number(Brooks)': 'BRK-ATM-55410',
      'TM Robot Serial Number(Brooks)': 'BRK-TMR-55411',
      'TM APC Valve(MKS)': 'MKS-APC-T3B-9902',
    };
    for (final row in item.tableRows) {
      final sn = snMap[row.label] ?? 'SN-${row.label.hashCode.abs() % 90000 + 10000}';
      for (final c in row.cells) {
        c.textValue = sn;
      }
    }
  }

  static void _fillLoadPort(InspectionItemResult item) {
    for (final row in item.tableRows) {
      for (var ci = 0; ci < row.cells.length; ci++) {
        if (row.cellKindStr == 'number') {
          final max = row.specMaxFor(ci) ?? 20;
          row.cells[ci].numberValue = double.parse((max * 0.6).toStringAsFixed(1));
          row.cells[ci].numberRawText = row.cells[ci].numberValue.toString();
        } else {
          row.cells[ci].judge = JudgeResult.ok;
        }
      }
    }
  }

  static void _fillClampRingMeasurement(InspectionItemResult item) {
    // 1.9 Clamp Ring 가공 측정 (12점, Spec 14.95~15.00mm) - 실제 CMM 측정
    // 결과지(원본 문서 p.15, PM1=M2201-06/PM2=M2201-02/PM3=M2206-14)의
    // 12개 포인트 실측값을 그대로 반영 (원본 데이터와 100% 동일, 전 포인트 PASS).
    const pm1Values = [
      14.975, 14.976, 14.975, 14.973, 14.977, 14.983,
      14.983, 14.972, 14.978, 14.975, 14.974, 14.973,
    ];
    const pm2Values = [
      14.967, 14.974, 14.975, 14.972, 14.971, 14.975,
      14.977, 14.973, 14.976, 14.971, 14.973, 14.970,
    ];
    const pm3Values = [
      14.979, 14.975, 14.978, 14.983, 14.980, 14.979,
      14.980, 14.977, 14.978, 14.981, 14.979, 14.980,
    ];
    for (final tab in item.measurementTabs) {
      final values = tab.tabName == 'PM1'
          ? pm1Values
          : tab.tabName == 'PM2'
          ? pm2Values
          : pm3Values;
      for (var i = 0; i < tab.values.length; i++) {
        final v = i < values.length ? values[i] : values[i % values.length];
        tab.values[i] = double.parse(v.toStringAsFixed(3));
      }
    }
  }

  static void _fillColdCycleTest(InspectionItemResult item) {
    // 4.1 Cold Cycle Test - 원본 문서(p.43) 그대로: Open loop Tune/Temp
    // Profile Tune 모두 "미실시", Error 발생 무(원본 데이터와 100% 동일).
    for (final row in item.tableRows) {
      switch (row.label) {
        case 'Recipe':
          for (final c in row.cells) {
            c.textValue = 'Cold';
          }
          break;
        case 'Open loop Tune':
        case 'Temp Profile Tune':
          for (final c in row.cells) {
            c.textValue = '미실시';
          }
          break;
        case 'Error 발생 유무':
          for (final c in row.cells) {
            c.judge = JudgeResult.ok;
          }
          break;
      }
    }
  }

  static void _fillHotCycleTest(InspectionItemResult item) {
    // 4.2 Hot Cycle Test - 원본 문서(p.43) PM1/PM2/PM3 실측값 그대로 반영
    // (Recipe 1000℃30S, Heater Pressure/T3B Position PM별 실측치, Error 무).
    const heaterPressure = [4.02, 3.91, 3.87]; // PM1/PM2/PM3, Spec 3~5Torr
    const t3bPosition = [45.5, 43.9, 44.4]; // PM1/PM2/PM3, Spec 43~46%
    for (final row in item.tableRows) {
      switch (row.label) {
        case 'Recipe':
          for (final c in row.cells) {
            c.textValue = '1000℃30S';
          }
          break;
        case 'Heater Pressure(Soak : 3~5Torr)':
          for (var ci = 0; ci < row.cells.length; ci++) {
            final v = heaterPressure[ci % heaterPressure.length];
            row.cells[ci].numberValue = v;
            row.cells[ci].numberRawText = v.toString();
          }
          break;
        case 'T3B Position(Soak : 43~46%)':
          for (var ci = 0; ci < row.cells.length; ci++) {
            final v = t3bPosition[ci % t3bPosition.length];
            row.cells[ci].numberValue = v;
            row.cells[ci].numberRawText = v.toString();
          }
          break;
        case 'Error 발생 유무':
          for (final c in row.cells) {
            c.judge = JudgeResult.ok;
          }
          break;
      }
    }
  }

  static void _fillRtoProfile(InspectionItemResult item) {
    // 4.3 RTO Profile - CXMT ISSG#1호기 RTO Matching Chart 참조 사진 첨부 확인.
    for (final row in item.tableRows) {
      for (final c in row.cells) {
        c.judge = JudgeResult.ok;
      }
    }
  }

  // ---------------- 일반 항목: 규칙 기반 자동 채움 ----------------

  static void _fillGeneric(InspectionItemResult item, Random rng) {
    switch (item.typeStr) {
      case 'dataTable':
        _fillGenericDataTable(item, rng);
        break;
      case 'measurement':
        _fillGenericMeasurement(item, rng);
        break;
      case 'simpleOkNg':
        _fillGenericSimpleOkNg(item, rng);
        break;
      case 'checklistTable':
        _fillGenericChecklist(item, rng);
        break;
      case 'photoLog':
        // 사진은 선택 사항 - 값 없이 완료 처리 가능
        break;
    }
  }

  static JudgeResult _weightedJudge(Random rng) {
    final v = rng.nextDouble();
    if (v < 0.78) return JudgeResult.ok;
    if (v < 0.92) return JudgeResult.ng;
    return JudgeResult.na;
  }

  static void _fillGenericDataTable(InspectionItemResult item, Random rng) {
    for (final row in item.tableRows) {
      switch (row.cellKindStr) {
        case 'okNg':
          final judge = _weightedJudge(rng);
          for (final c in row.cells) {
            c.judge = judge;
          }
          if (judge == JudgeResult.ng) {
            final reasons = item.ngReasonOptions.isNotEmpty
                ? item.ngReasonOptions
                : const ['이상 있음', '기타'];
            row.ngCauses = [reasons.first];
            row.ngDetail = '${row.label} 항목에서 이상 확인, 현장 조치 후 재확인 완료.';
          }
          break;
        case 'number':
          for (var ci = 0; ci < row.cells.length; ci++) {
            final min = row.specMinFor(ci);
            final max = row.specMaxFor(ci);
            double v;
            final outOfRange = rng.nextDouble() < 0.08;
            if (min != null && max != null) {
              v = outOfRange ? max * 1.15 : (min + max) / 2;
            } else if (max != null) {
              v = outOfRange ? max * 1.15 : max * 0.6;
            } else if (min != null) {
              v = outOfRange ? min * 0.7 : min * 1.2;
            } else {
              v = double.parse((rng.nextDouble() * 10).toStringAsFixed(2));
            }
            row.cells[ci].numberValue = double.parse(v.toStringAsFixed(3));
            row.cells[ci].numberRawText = row.cells[ci].numberValue.toString();
          }
          break;
        case 'text':
          for (var ci = 0; ci < row.cells.length; ci++) {
            final cell = row.cells[ci];
            if (row.makerPnSn) {
              cell.makerValue = 'MKS';
              cell.pnValue = 'STD-${1000 + rng.nextInt(8999)}';
              cell.snValue = 'SN${100000 + rng.nextInt(899999)}';
            } else {
              cell.textValue = row.label.length > 14
                  ? 'CFG-${100 + rng.nextInt(899)}'
                  : '${row.label.hashCode.abs() % 9000 + 1000}';
            }
          }
          break;
        case 'choice':
          // 정해진 옵션(예: I/Fork, Original/Point Contact, K/W) 중 하나를
          // 무작위로 선택해 넣는다(2.31 Quartz Blade, 2.32 Load Lock A/B,
          // 4.4 Edge Ring RTO Seasoning CH#A/B/C Type 등).
          for (final cell in row.cells) {
            if (row.choiceOptions.isNotEmpty) {
              cell.textValue =
                  row.choiceOptions[rng.nextInt(row.choiceOptions.length)];
            }
          }
          break;
      }
    }
  }

  static void _fillGenericMeasurement(InspectionItemResult item, Random rng) {
    for (final tab in item.measurementTabs) {
      for (var i = 0; i < tab.values.length; i++) {
        final mid = (tab.specMin + tab.specMax) / 2;
        final outOfRange = rng.nextDouble() < 0.06;
        final v = outOfRange
            ? tab.specMax + (tab.specMax - tab.specMin) * 0.5
            : mid + ((i % 3) - 1) * (tab.specMax - tab.specMin) * 0.08;
        tab.values[i] = double.parse(v.toStringAsFixed(3));
      }
    }
  }

  static void _fillGenericSimpleOkNg(InspectionItemResult item, Random rng) {
    final judge = _weightedJudge(rng);
    item.overallResult = judge;
    if (judge == JudgeResult.ng) {
      final reasons = item.ngReasonOptions.isNotEmpty
          ? item.ngReasonOptions
          : const ['외관 손상 / 파손', '이물질 / 오염', '구성품 누락', '기타'];
      item.ngCauses = [reasons.first];
      item.ngDetail = '${item.shortTitle} 확인 중 이상 발견, 조치 완료.';
    }
  }

  static void _fillGenericChecklist(InspectionItemResult item, Random rng) {
    for (final row in item.checklistRows) {
      final v = rng.nextDouble();
      row.result = v < 0.85 ? JudgeResult.ok : JudgeResult.ng;
    }
    if (item.checklistRows.any((r) => r.result == JudgeResult.ng)) {
      item.ngCauses = item.ngReasonOptions.isNotEmpty
          ? [item.ngReasonOptions.first]
          : ['기타'];
      item.ngDetail = '체크리스트 일부 항목에서 이상 확인, 조치 완료.';
    }
  }
}
