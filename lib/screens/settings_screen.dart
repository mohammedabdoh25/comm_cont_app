import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../utils/pdf_generator.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _currencyCtrl = TextEditingController();
  final _defaultFeeCtrl = TextEditingController();
  final _headerRightCtrl = TextEditingController();
  final _headerCenterCtrl = TextEditingController();
  final _headerLeftCtrl = TextEditingController();
  final _footerRightCtrl = TextEditingController();
  final _footerLeftCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await PdfGenerator.loadSettings();
    setState(() {
      _currencyCtrl.text = s.currency;
      _defaultFeeCtrl.text = s.defaultFee.toStringAsFixed(0);
      _headerRightCtrl.text = s.headerRight;
      _headerCenterCtrl.text = s.headerCenter;
      _headerLeftCtrl.text = s.headerLeft;
      _footerRightCtrl.text = s.footerRightSig;
      _footerLeftCtrl.text = s.footerLeftSig;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency', _currencyCtrl.text.trim());
    await prefs.setDouble('defaultFee', double.tryParse(_defaultFeeCtrl.text) ?? 1000.0);
    await prefs.setString('headerRight', _headerRightCtrl.text);
    await prefs.setString('headerCenter', _headerCenterCtrl.text);
    await prefs.setString('headerLeft', _headerLeftCtrl.text);
    await prefs.setString('footerRightSig', _footerRightCtrl.text);
    await prefs.setString('footerLeftSig', _footerLeftCtrl.text);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ إعدادات الترويسة والتذييل بنجاح')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تهيئة التطبيق وترويسة التقارير')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('الإعدادات المالية الافتراضية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _currencyCtrl,
                  decoration: const InputDecoration(labelText: 'العملة (مثال: ريال)', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _defaultFeeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'المبلغ الافتراضي للطالب', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const Divider(height: 32),
          const Text('ترويسة تقارير PDF (الرأس - مثل الإكسل)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _headerRightCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'الترويسة اليمنى (الوزارة / المديرية)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _headerCenterCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'الترويسة الوسطى (عنوان المدرسة والكشف)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _headerLeftCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'الترويسة اليسرى (التاريخ / الرقم)', border: OutlineInputBorder()),
          ),
          const Divider(height: 32),
          const Text('تواقيع التقارير (التذييل)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _footerRightCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'التوقيع الأيمن (أمين الصندوق / المحصل)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _footerLeftCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'التوقيع الأيسر (مدير المدرسة)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('حفظ الإعدادات'),
          ),
        ],
      ),
    );
  }
}
