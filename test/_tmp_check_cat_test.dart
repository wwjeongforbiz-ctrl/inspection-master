import 'package:flutter_app/utils/item_category.dart';

void main() {
  final ids = [
    'rpna_kr_1_1_sticker',
    'rpna_kr_2_10_apc_sn',
    'rpna_kr_3_1_sw',
    'rpna_kr_4_1_hot_cycle',
    'rpna_kr_5_wire_connection_check_1',
    'rpna_kr_6_elec_setting_jumper',
    'lprr_1_1_sticker',
    'lprr_3_1_sw',
    'mp_1_1_sticker',
    'mp_3_1_sw',
    'mp_4_1_hot_cycle',
    'mp_5_wire_connection_check_1',
    'mp_skh_1_1_sticker',
    'mp_skh_3_1_sw',
  ];
  for (final id in ids) {
    print('$id -> ${itemCategoryForTemplateId(id)}');
  }
}
